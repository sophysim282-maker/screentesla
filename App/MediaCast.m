#import "MediaCast.h"
#import "BoundedDownload.h"
#if TARGET_OS_IPHONE
#import <AVFoundation/AVFoundation.h>
#endif
// Build 119: "Keep playing". When it is on, a pause or stop that YouTube sends (iOS makes YouTube do this
// when another app, such as a Telegram voice message, takes the sound) does not pause the car video.
// The phone already knows where the pieces of this video are, so the car plays on to the end of it.
// Pause from ScreenLink's own button and from the car screen still works. Off in tests and the extension.
static BOOL SLKeepPlaying(void){
#if TARGET_OS_IPHONE && !SL_BROADCAST_EXTENSION
    return [NSUserDefaults.standardUserDefaults boolForKey:@"keepPlaying"];
#else
    return NO;
#endif
}
static BOOL SLPhoneSound(void){
#if TARGET_OS_IPHONE && !SL_BROADCAST_EXTENSION
    return [NSUserDefaults.standardUserDefaults boolForKey:@"phoneSound"];
#else
    return NO;
#endif
}
static NSString *SLOtherSound(void){
#if TARGET_OS_IPHONE && !SL_BROADCAST_EXTENSION
    AVAudioSession *session=AVAudioSession.sharedInstance;return [NSString stringWithFormat:@"other app sound playing: %@, asks others to be quiet: %@",session.isOtherAudioPlaying?@"yes":@"no",session.secondaryAudioShouldBeSilencedHint?@"yes":@"no"];
#else
    return @"";
#endif
}
#import "HLSPlaylist.h"
#import <sys/socket.h>
#import <unistd.h>
#import <math.h>

@interface MediaCast () {
    NSCondition *_ready;
    dispatch_queue_t _events;
    int _reverse;
    void *_reverseConnection;
    NSString *_appleSession,*_epoch,*_primary,*_uuid;
    NSMutableDictionary *_resources,*_identifiers,*_cache,*_pending,*_late;
    // Build 114 warm-up: first pieces downloaded before the car asks (see warmSegments:).
    NSMutableDictionary *_warm;NSMutableSet *_warming;NSMutableOrderedSet *_warmTargets;NSInteger _warmBytes;BOOL _warmLogged;
    NSMutableDictionary *_playlistLinks,*_playlistTimes,*_inflight;
    NSMutableArray *_retiredLinks;
    NSMutableOrderedSet *_selectedPlaylists;
    NSMutableOrderedSet *_prefetch;
    NSArray<NSNumber *> *_sourceHeights;
    NSUInteger _requestID,_command;
    BOOL _active,_paused,_readyToPlay;
    double _position,_duration,_start,_fraction,_heartbeat,_rate,_seekPosition,_endedAt;
    NSString *_commandKind;
    NSString *_error,*_eventState;
    // Build 149: read-ahead store. While the internet is good the phone downloads the next pieces of the
    // playing video (up to about 3 minutes) into phone storage, so a minute without internet does not stop
    // the car. Deleted when the video changes or stops.
    NSMutableDictionary<NSString *,NSArray *> *_pieceLists;      // playlist location -> @[@[url, seconds], ...]
    NSMutableDictionary<NSString *,NSArray *> *_pieceAt;         // piece url -> @[playlist location, index]
    NSMutableDictionary<NSString *,NSString *> *_ahead;          // piece url -> file path
    NSMutableDictionary<NSString *,NSNumber *> *_aheadFront,*_aheadActive;
    NSMutableSet<NSString *> *_aheadLoading;
    NSString *_aheadEpoch;long long _aheadBytes;NSUInteger _aheadFiles;
    NSMutableArray<NSNumber *> *_slowRatios;BOOL _slowWarned;
}
@end
static NSData *plistData(id object){return [NSPropertyListSerialization dataWithPropertyList:object format:NSPropertyListXMLFormat_v1_0 options:0 error:NULL];}
static NSDictionary *readPlist(NSData *data){id object=[NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:NULL error:NULL];return [object isKindOfClass:NSDictionary.class]?object:nil;}
static NSString *header(http_request_t *r,const char *key){const char *v=http_request_get_header(r,key);return v?[NSString stringWithUTF8String:v]:@"";}
static BOOL webURL(NSURL *url){return [@[@"http",@"https"] containsObject:url.scheme.lowercaseString] && url.host.length && !url.user.length && !url.password.length;}
static BOOL virtualURL(NSURL *url){return [url.scheme.lowercaseString isEqual:@"mlhls"] && url.host.length;}
// Build 111 (TikTok test): YouTube hands over a playlist ("hls"). A web page video is usually one
// plain file ("file"); the car page plays that with the browser's own video element.
@protocol SLMediaHeadersAPI
+ (NSDictionary<NSString *,NSString *> *)headersForHost:(NSString *)host;
@end
// Build 114: which of YouTube's lists will the car use? Same rule as the car page (chooseVariant in
// CanvasPlayer.js): the tallest picture not above the wanted quality (Auto and 1080p: at most 1080 lines
// and 1920x1088 points; 720p: 1280x720; the 1440p / 4K tests: their own size), then the highest data rate.
// Returns the picture list and its sound list, as full addresses. A wrong guess only wastes one download.
static NSString *SLWarmAttribute(NSString *line,NSString *name){NSRange r=[line rangeOfString:[name stringByAppendingString:@"=\""]];if(r.location==NSNotFound)return nil;NSString *rest=[line substringFromIndex:NSMaxRange(r)];NSRange end=[rest rangeOfString:@"\""];return end.location==NSNotFound?nil:[rest substringToIndex:end.location];}
static NSArray<NSString *> *SLWarmPick(NSString *text,NSURL *base,NSInteger wanted){
    NSArray<NSString *> *lines=[text componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet];NSCharacterSet *space=NSCharacterSet.whitespaceCharacterSet;
    NSInteger limitHeight=wanted>=1440?wanted:(wanted>0?MIN(1080,wanted):1080);long long limitPoints=wanted>=2160?3840LL*2176:(wanted>=1440?2560LL*1440:(wanted==720?1280LL*720:1920LL*1088));
    NSString *best=nil,*group=nil;NSInteger bestHeight=-1;long long bestRate=-1;
    for(NSUInteger i=0;i<lines.count;i++){NSString *line=[lines[i] stringByTrimmingCharactersInSet:space];if(![line hasPrefix:@"#EXT-X-STREAM-INF:"])continue;
        NSInteger width=0,height=0;long long rate=0;NSRange r=[line rangeOfString:@"RESOLUTION="];
        if(r.location!=NSNotFound){NSScanner *scan=[NSScanner scannerWithString:[line substringFromIndex:NSMaxRange(r)]];[scan scanInteger:&width];[scan scanString:@"x" intoString:NULL];[scan scanInteger:&height];}
        r=[line rangeOfString:@",BANDWIDTH="];if(r.location==NSNotFound)r=[line rangeOfString:@":BANDWIDTH="];if(r.location!=NSNotFound)[[NSScanner scannerWithString:[line substringFromIndex:NSMaxRange(r)]] scanLongLong:&rate];
        NSString *uri=nil;for(NSUInteger j=i+1;j<lines.count;j++){NSString *next=[lines[j] stringByTrimmingCharactersInSet:space];if(!next.length||[next hasPrefix:@"#"])continue;uri=next;break;}
        if(!uri||height<=0||height>limitHeight||(width>0&&(long long)width*height>limitPoints))continue;
        if(height>bestHeight||(height==bestHeight&&rate>bestRate)){bestHeight=height;bestRate=rate;best=uri;group=SLWarmAttribute(line,@"AUDIO");}
    }
    NSString *sound=nil;
    for(NSString *raw in lines){NSString *line=[raw stringByTrimmingCharactersInSet:space];if(![line hasPrefix:@"#EXT-X-MEDIA:"]||![line containsString:@"TYPE=AUDIO"])continue;
        if(group&&![SLWarmAttribute(line,@"GROUP-ID") isEqual:group])continue;NSString *uri=SLWarmAttribute(line,@"URI");if(!uri)continue;
        if(!sound||[line containsString:@"DEFAULT=YES"]){sound=uri;if([line containsString:@"DEFAULT=YES"])break;}}
    NSMutableArray<NSString *> *picks=[NSMutableArray array];
    for(NSString *uri in @[best?:@"",sound?:@""]){if(!uri.length)continue;NSString *full=[NSURL URLWithString:uri relativeToURL:base].absoluteURL.absoluteString;if(full.length&&![picks containsObject:full])[picks addObject:full];}
    return picks;
}
static NSString *SLMediaKind(NSString *location){NSURL *url=location.length?[NSURL URLWithString:location]:nil;if(!url||virtualURL(url))return @"hls";return [url.path.lowercaseString containsString:@".m3u8"]?@"hls":@"file";}
static BOOL stablePlaylist(NSData *data){NSString *text=[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding];return [text hasPrefix:@"#EXTM3U"] && ([text containsString:@"#EXT-X-ENDLIST"] || [text containsString:@"#EXT-X-STREAM-INF:"] || [text containsString:@"#EXT-X-I-FRAME-STREAM-INF:"]);}
static BOOL sendBytes(int fd,NSData *data){const char *p=data.bytes;NSUInteger n=data.length;while(n){ssize_t k=send(fd,p,n,0);if(k<0 && errno==EINTR)continue;if(k<=0)return NO;p+=k;n-=(NSUInteger)k;}return YES;}
// Build 122 (TikTok): whole file videos kept on the phone for a short time (the playing one and the next
// ones on the page). The car asks for a file video in byte ranges; with the whole file here every range is
// answered at once from memory, so the next video starts without waiting for the internet.
static NSString *SLAheadFolder(void){return [NSTemporaryDirectory() stringByAppendingPathComponent:@"ScreenLinkAhead"];}
static const double SLAheadSeconds=180;static const long long SLAheadBudget=900LL*1024*1024;static const NSInteger SLAheadParallel=3;
static __weak MediaCast *SLCurrentCast;
static NSMutableDictionary<NSString *,NSData *> *SLFiles;static NSMutableArray<NSString *> *SLFileOrder;static NSMutableSet<NSString *> *SLFileLoading;
static NSData *SLWholeFile(NSString *location){@synchronized(MediaCast.class){return location?SLFiles[location]:nil;}}
// Build 178: "Play the next YouTube video" switch (Home → Auto). On by default.
static BOOL SLAutoNext(void){id v=[NSUserDefaults.standardUserDefaults objectForKey:@"autoNextVideo"];return v?[v boolValue]:YES;}
@implementation MediaCast
+ (NSDictionary *)currentProgress {
    MediaCast *cast=SLCurrentCast;if(!cast)return @{};
    [cast->_ready lock];NSDictionary *answer=@{@"position":@(cast->_position),@"duration":@(cast->_duration),@"active":@(cast->_active),@"epoch":cast->_epoch?:@"",@"kind":SLMediaKind(cast->_primary)};[cast->_ready unlock];return answer;
}
+ (void)prefetchFile:(NSString *)location {
    NSURL *url=location.length?[NSURL URLWithString:location]:nil;if(!url||!webURL(url)||![SLMediaKind(location) isEqual:@"file"])return;
    @synchronized(MediaCast.class){if(!SLFiles){SLFiles=[NSMutableDictionary dictionary];SLFileOrder=[NSMutableArray array];SLFileLoading=[NSMutableSet set];}
        if(SLFiles[location]||[SLFileLoading containsObject:location]||SLFileLoading.count>=2)return;[SLFileLoading addObject:location];}
    MediaCast *cast=SLCurrentCast;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:url];[request setValue:@"AppleCoreMedia/1.0 ScreenLink" forHTTPHeaderField:@"User-Agent"];
        Class provider=NSClassFromString(@"SLMediaHeaders");NSDictionary *more=provider&&url.host.length?[(id<SLMediaHeadersAPI>)provider headersForHost:url.host]:nil;if([more isKindOfClass:NSDictionary.class])for(NSString *name in more)if([more[name] isKindOfClass:NSString.class])[request setValue:more[name] forHTTPHeaderField:name];
        NSDictionary *download=SLBoundedDownload(request,40*1024*1024);NSData *data=download[@"data"];BOOL good=[download[@"code"] integerValue]==200&&data.length>1024;
        @synchronized(MediaCast.class){[SLFileLoading removeObject:location];
            if(good){SLFiles[location]=data;[SLFileOrder addObject:location];NSUInteger total=0;for(NSData *each in SLFiles.allValues)total+=each.length;
                while(SLFileOrder.count>4||(total>96*1024*1024&&SLFileOrder.count>1)){NSString *old=SLFileOrder.firstObject;total-=SLFiles[old].length;[SLFiles removeObjectForKey:old];[SLFileOrder removeObjectAtIndex:0];}}}
        [cast log:good?[NSString stringWithFormat:@"MEDIA FILE READY: a whole video is on the phone (%lu KB, %.1f s). The car gets its parts from memory.",(unsigned long)(data.length/1024),[download[@"ms"] doubleValue]/1000.0]:[NSString stringWithFormat:@"MEDIA FILE NOT PREPARED: HTTP %ld, %@.",(long)[download[@"code"] integerValue],download[@"why"]?:@"no data"]];
    });
}
- (instancetype)init{if((self=[super init])){_ready=[NSCondition new];_pieceLists=[NSMutableDictionary dictionary];_pieceAt=[NSMutableDictionary dictionary];_ahead=[NSMutableDictionary dictionary];_aheadFront=[NSMutableDictionary dictionary];_aheadActive=[NSMutableDictionary dictionary];_aheadLoading=[NSMutableSet set];_slowRatios=[NSMutableArray array];[NSFileManager.defaultManager removeItemAtPath:SLAheadFolder() error:nil];_events=dispatch_queue_create("ScreenLink.media.events",DISPATCH_QUEUE_SERIAL);_reverse=-1;_resources=[NSMutableDictionary dictionary];_identifiers=[NSMutableDictionary dictionary];_cache=[NSMutableDictionary dictionary];_late=[NSMutableDictionary dictionary];_pending=[NSMutableDictionary dictionary];_prefetch=[NSMutableOrderedSet orderedSet];_playlistLinks=[NSMutableDictionary dictionary];_playlistTimes=[NSMutableDictionary dictionary];_inflight=[NSMutableDictionary dictionary];_retiredLinks=[NSMutableArray array];_selectedPlaylists=[NSMutableOrderedSet orderedSet];_warm=[NSMutableDictionary dictionary];_warming=[NSMutableSet set];_warmTargets=[NSMutableOrderedSet orderedSet];_epoch=NSUUID.UUID.UUIDString;}return self;}
- (void)log:(NSString *)text{if(self.status)self.status(text);}
- (BOOL)active{[_ready lock];BOOL value=_active;[_ready unlock];return value;}
- (BOOL)videoIsLive{[_ready lock];BOOL value=_active && _readyToPlay && NSProcessInfo.processInfo.systemUptime-_heartbeat<10;[_ready unlock];return value;}
// Build 81: long YouTube videos send ~1000 segments per quality and 6 qualities; 4096
// references filled up, PiP could not load ("MEDIA PLAYLIST CAPACITY"), and iOS then
// suspended the app. The main app allows 16384; the memory-limited extension keeps 4096.
#if SL_BROADCAST_EXTENSION
#define SL_MEDIA_REGISTRY_LIMIT 4096
#else
#define SL_MEDIA_REGISTRY_LIMIT 16384
#endif
- (NSString *)registerURL:(NSString *)url{
    NSString *identifier=_identifiers[url];
    if(!identifier){if(_resources.count>=SL_MEDIA_REGISTRY_LIMIT)return nil;identifier=NSUUID.UUID.UUIDString;_resources[identifier]=url;_identifiers[url]=identifier;}
    return [NSString stringWithFormat:@"/media/resource/%@?token=%@",identifier,self.token];
}
// Registry mutation is serialized by _ready, and publication is transactional.
// UUID resource paths preserve compatibility with every existing website loader.
- (NSString *)rewrite:(NSString *)text base:(NSURL *)base owner:(NSString *)owner epoch:(NSString *)epoch code:(NSInteger *)code {
    NSMutableOrderedSet *urls=[NSMutableOrderedSet orderedSet];__block NSString *reason=nil;NSError *error=nil;
    NSString *valid=SLRewritePlaylist(text,^NSString *(NSString *uri){
        NSURL *target=[NSURL URLWithString:uri relativeToURL:base].absoluteURL;
        if(!webURL(target)&&!virtualURL(target)){reason=@"unsupported URI scheme or authority";return nil;}
        if([target.absoluteString lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>16384){reason=@"URI size limit";return nil;}
        [urls addObject:target.absoluteString];return uri;
    },&error);
    if(!valid){*code=422;[self log:[@"MEDIA PLAYLIST INVALID: " stringByAppendingString:reason?:error.localizedDescription?:@"invalid HLS"]];return nil;}
    [_ready lock];
    if(![epoch isEqual:_epoch]||!_active){[_ready unlock];*code=410;[self log:@"MEDIA PLAYLIST STALE: playback epoch changed."];return nil;}
    double now=NSProcessInfo.processInfo.systemUptime;
    for(NSString *key in _playlistLinks.allKeys)if(!_paused&&![key isEqual:_primary]&&![_selectedPlaylists containsObject:key]&&now-[_playlistTimes[key] doubleValue]>120){[_playlistLinks removeObjectForKey:key];[_playlistTimes removeObjectForKey:key];}
    NSIndexSet *expired=[_retiredLinks indexesOfObjectsPassingTest:^BOOL(NSDictionary *entry,NSUInteger index,BOOL *stop){return [entry[@"until"] doubleValue]<=now;}];[_retiredLinks removeObjectsAtIndexes:expired];
    NSMutableDictionary *mapping=[NSMutableDictionary dictionary];NSMutableSet *next=[NSMutableSet set],*keep=[NSMutableSet setWithArray:_inflight.allKeys];
    if(_primary&&_identifiers[_primary])[keep addObject:_identifiers[_primary]];
    for(NSString *url in urls){NSString *identifier=_identifiers[url]?:NSUUID.UUID.UUIDString;mapping[url]=identifier;[next addObject:identifier];}
    [keep unionSet:next];for(NSString *key in _playlistLinks)if(![key isEqual:owner])[keep unionSet:_playlistLinks[key]];
    for(NSDictionary *entry in _retiredLinks)[keep unionSet:entry[@"ids"]];
    NSSet *old=_playlistLinks[owner];double until=[_playlistTimes[owner] doubleValue]+30;BOOL retiring=old&&![old isEqual:next]&&until>now;
    if(retiring)[keep unionSet:old];
    if(keep.count>SL_MEDIA_REGISTRY_LIMIT||(!_playlistLinks[owner]&&_playlistLinks.count>=64)||(retiring&&_retiredLinks.count>=64)){
        [_ready unlock];*code=503;[self log:@"MEDIA PLAYLIST CAPACITY: active/in-flight references fill bounded registry; retry after snapshot grace."];return nil;
    }
    if(retiring)[_retiredLinks addObject:@{@"ids":old,@"until":@(until)}];
    for(NSString *identifier in _resources.allKeys)if(![keep containsObject:identifier]){NSString *url=_resources[identifier];[_resources removeObjectForKey:identifier];[_identifiers removeObjectForKey:url];[_cache removeObjectForKey:url];}
    for(NSString *url in mapping){_identifiers[url]=mapping[url];_resources[mapping[url]]=url;}
    _playlistLinks[owner]=next;_playlistTimes[owner]=@(now);NSString *token=self.token;
    NSString *rewritten=SLRewritePlaylist(text,^NSString *(NSString *uri){NSString *url=[NSURL URLWithString:uri relativeToURL:base].absoluteURL.absoluteString;return [NSString stringWithFormat:@"/media/resource/%@?token=%@",mapping[url],token];},NULL);
    [_ready unlock];*code=200;return rewritten;
}
- (void)sendEvent:(NSDictionary *)object session:(NSString *)session{
    NSData *body=plistData(object);if(!body)return;
    NSString *head=[NSString stringWithFormat:@"POST /event HTTP/1.1\r\nX-Apple-Session-ID: %@\r\nContent-Type: text/x-apple-plist+xml\r\nContent-Length: %lu\r\n\r\n",session,(unsigned long)body.length];
    NSMutableData *bytes=[[head dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];[bytes appendData:body];
    dispatch_async(_events,^{
        [self->_ready lock];int fd=([session isEqual:self->_appleSession] && self->_reverse>=0)?dup(self->_reverse):-1;[self->_ready unlock];
        if(fd<0){[self log:@"MEDIA: no reverse AirPlay channel. Re-select ScreenLink in YouTube's AirPlay menu."];return;}
        struct timeval timeout={2,0};setsockopt(fd,SOL_SOCKET,SO_SNDTIMEO,&timeout,sizeof timeout);
#ifdef SO_NOSIGPIPE
        int one=1;setsockopt(fd,SOL_SOCKET,SO_NOSIGPIPE,&one,sizeof one);
#endif
        BOOL sent=sendBytes(fd,bytes);close(fd);if(!sent)[self log:@"MEDIA: AirPlay reverse-channel send failed."];
    });
}
- (void)drivePrefetch {
    [_ready lock];NSString *next=nil;
    if(_active && _reverse>=0 && !_pending.count)while(_prefetch.count){NSString *candidate=_prefetch.firstObject;[_prefetch removeObjectAtIndex:0];if(!_cache[candidate]){next=candidate;break;}}
    [_ready unlock];if(next)[self requestURL:next];
}
- (void)prefetchChildren:(NSData *)data base:(NSString *)location {
    NSString *text=[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding];
    if(![text containsString:@"#EXT-X-STREAM-INF:"] && ![text containsString:@"#EXT-X-MEDIA:"])return;
    NSMutableOrderedSet *children=[NSMutableOrderedSet orderedSet];NSURL *base=[NSURL URLWithString:location];
    SLRewritePlaylist(text,^NSString *(NSString *uri){NSURL *target=[NSURL URLWithString:uri relativeToURL:base].absoluteURL;if(virtualURL(target) && children.count<64)[children addObject:target.absoluteString];return uri;},NULL);
    // Build 114: YouTube offers about 20 lists and they are fetched one at a time. Fetch the two the car
    // will really use (its picture quality and the sound) first, and remember them for the piece warm-up.
    NSArray<NSString *> *first=SLWarmPick(text,base,self.warmHeight);NSMutableOrderedSet *ordered=[NSMutableOrderedSet orderedSet];
    for(NSString *pick in first)if([children containsObject:pick])[ordered addObject:pick];[ordered unionOrderedSet:children];
    [_ready lock];if(_active && [location isEqual:_primary]){for(NSString *pick in first)if([children containsObject:pick])[_warmTargets addObject:pick];NSMutableOrderedSet *queue=[NSMutableOrderedSet orderedSet];for(NSString *child in ordered)if(!_cache[child] && !_pending[child])[queue addObject:child];[queue unionOrderedSet:_prefetch];[_prefetch removeAllObjects];[_prefetch unionOrderedSet:queue];}[_ready unlock];
    [self drivePrefetch];
}
// Build 114: when one of those two lists arrives, download its first pieces at once, in the background.
// The car asks for them a moment later and gets them from memory instead of waiting for YouTube.
- (void)warmSegments:(NSData *)data location:(NSString *)location {
    [_ready lock];BOOL target=_active&&[_warmTargets containsObject:location];NSString *epoch=_epoch;if(target)[_warmTargets removeObject:location];[_ready unlock];
    if(!target)return;
    NSString *text=[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding];
    if(![text hasPrefix:@"#EXTM3U"]||[text containsString:@"#EXT-X-STREAM-INF:"]||[text containsString:@"#EXT-X-BYTERANGE"])return;
    NSURL *base=[NSURL URLWithString:location];NSMutableArray<NSString *> *urls=[NSMutableArray array];
    SLRewritePlaylist(text,^NSString *(NSString *uri){NSURL *piece=[NSURL URLWithString:uri relativeToURL:base].absoluteURL;if(webURL(piece)&&urls.count<2&&![urls containsObject:piece.absoluteString])[urls addObject:piece.absoluteString];return uri;},NULL);
    for(NSString *url in urls){
        [_ready lock];BOOL go=[epoch isEqual:_epoch]&&!_warm[url]&&![_warming containsObject:url]&&_warmBytes<48*1024*1024;if(go)[_warming addObject:url];BOOL say=go&&!_warmLogged;if(say)_warmLogged=YES;[_ready unlock];
        if(!go)continue;
        if(say)[self log:@"MEDIA WARM-UP: downloading the first pieces of this video now, before the car asks for them."];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
            NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];[request setValue:@"AppleCoreMedia/1.0 ScreenLink" forHTTPHeaderField:@"User-Agent"];
            NSDictionary *download=SLBoundedDownload(request,16*1024*1024);NSData *body=download[@"data"];NSInteger code=[download[@"code"] integerValue];
            [self->_ready lock];[self->_warming removeObject:url];
            if([epoch isEqual:self->_epoch]&&code==200&&body.length){self->_warm[url]=@{@"data":body,@"mime":download[@"mime"]?:@"application/octet-stream"};self->_warmBytes+=(NSInteger)body.length;}
            [self->_ready broadcast];[self->_ready unlock];
        });
    }
}
- (void)recordSourceHeights:(NSData *)data location:(NSString *)location epoch:(NSString *)epoch{
    NSString *text=[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding];NSArray *heights=SLPlaylistVideoHeights(text?:@"");if(!heights.count)return;
    [_ready lock];BOOL changed=[location isEqual:_primary]&&(!epoch||[epoch isEqual:_epoch])&&![_sourceHeights isEqual:heights];if(changed)_sourceHeights=heights;[_ready unlock];
    if(changed)[self log:[NSString stringWithFormat:@"MEDIA SOURCE RESOLUTIONS: %@p. These are YouTube-offered variants; no upscaling.",[heights componentsJoinedByString:@"p, "]]];
}
- (void)requestURL:(NSString *)url{
    [_ready lock];
    NSDictionary *cached=_cache[url];BOOL fresh=cached&&[cached[@"code"] integerValue]==200&&(stablePlaylist(cached[@"data"])||NSProcessInfo.processInfo.systemUptime-[cached[@"time"] doubleValue]<2);
    if(!_active || _pending[url] || fresh){[_ready unlock];return;}
    NSUInteger request=++_requestID;_pending[url]=@(request);NSString *session=_appleSession;[_ready unlock];
    NSDictionary *headers=@{@"X-Playback-Session-Id":session,@"User-Agent":@"AppleCoreMedia/1.0.0.11B554a (Apple TV; U; CPU OS 7_0_4 like Mac OS X; en_us"};
    NSDictionary *params=@{@"FCUP_Response_ClientInfo":@1,@"FCUP_Response_ClientRef":@40030004,@"FCUP_Response_RequestID":@(request),@"FCUP_Response_URL":url,@"sessionID":@1,@"FCUP_Response_Headers":headers};
    [self sendEvent:@{@"sessionID":@1,@"type":@"unhandledURLRequest",@"request":params} session:session];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,12*NSEC_PER_SEC),_events,^{
        [self->_ready lock];BOOL expired=[self->_pending[url] isEqual:@(request)];if(expired){[self->_pending removeObjectForKey:url];NSMutableSet *lateIDs=self->_late[url];if(![lateIDs isKindOfClass:NSMutableSet.class]){lateIDs=[NSMutableSet set];self->_late[url]=lateIDs;}[lateIDs addObject:@(request)];[self->_ready broadcast];}[self->_ready unlock];
        if(expired){[self log:@"MEDIA: a playlist request timed out; retaining the current session for retry."];[self drivePrefetch];}
    });
}
- (NSDictionary *)state{[_ready lock];NSString *path=_primary?[self registerURL:_primary]:nil;NSDictionary *state=@{@"receiverProfile":@"AppleTV3,2",@"sourceHeights":_sourceHeights?:@[],@"active":@(_active),@"ready":@(_readyToPlay),@"epoch":_epoch,@"url":path?:@"",@"command":@(_command),@"commandKind":_commandKind?:@"rate",@"seek":@(_seekPosition),@"paused":@(_paused),@"position":@(_position),@"duration":@(_duration),@"start":@(_start),@"fraction":@(_fraction),@"error":_error?:@"",@"kind":SLMediaKind(_primary),@"phoneAhead":@([_aheadEpoch isEqual:_epoch]?[self aheadSecondsLocked]:0)};[_ready unlock];return state;}
- (void)report:(NSDictionary *)report{
    NSString *event=nil,*session=nil,*newError=nil;[_ready lock];
    if(![report[@"epoch"] isEqual:_epoch] || !_active){[_ready unlock];return;}
    double position=[report[@"position"] doubleValue],duration=[report[@"duration"] doubleValue];
    if(isfinite(position) && position>=0)_position=position;if(isfinite(duration) && duration>=0)_duration=duration;
    _heartbeat=NSProcessInfo.processInfo.systemUptime;if([report[@"command"] unsignedIntegerValue]==_command){_paused=[report[@"paused"] boolValue];_rate=_paused?0:1;}_readyToPlay=[report[@"ready"] boolValue];
    NSString *error=[report[@"error"] isKindOfClass:NSString.class]?report[@"error"]:nil;
    if(!error.length && _readyToPlay)_error=nil;
    if(error.length && ![error isEqual:_error]){_error=[error substringToIndex:MIN(error.length,240)];newError=_error;}
    NSString *next=[report[@"ended"] boolValue]?@"stopped":(_readyToPlay?([report[@"paused"] boolValue]?@"paused":@"playing"):@"loading");
    if(![next isEqual:_eventState]){_eventState=next;event=next;session=_appleSession;}
    // Build 172: a video that played to its end looks finished to YouTube (position at the end, not playing),
    // so YouTube's Autoplay can send the next video.
    BOOL endedNow=[next isEqual:@"stopped"]&&event!=nil;
    BOOL autoNext=SLAutoNext();
    if([next isEqual:@"stopped"]){_active=NO;if(autoNext){_readyToPlay=NO;_rate=0;if(_duration>0)_position=_duration;}if(endedNow)_endedAt=NSProcessInfo.processInfo.systemUptime;}[_ready unlock];
    if(endedNow)[self log:autoNext?@"VIDEO ENDED on the car. Waiting for YouTube to send the next video (YouTube Autoplay must be ON in YouTube's settings).":@"VIDEO ENDED on the car. Auto next video is OFF in ScreenLink (Home → Auto)."];
    if(newError)[self log:[@"MEDIA BROWSER ERROR: " stringByAppendingString:newError]];
    if(event){NSString *carEvent=event;dispatch_async(dispatch_get_main_queue(),^{[NSNotificationCenter.defaultCenter postNotificationName:@"SLCarVideoEvent" object:carEvent];});[self sendEvent:@{@"category":@"video",@"state":event} session:session];[self log:[NSString stringWithFormat:@"MEDIA BROWSER %@: video-only playback state reported.",event.uppercaseString]];}
}
- (void)connectionClosed:(void *)connection{[_ready lock];if(connection==_reverseConnection){if(_reverse>=0)close(_reverse);_reverse=-1;_reverseConnection=NULL;[_pending removeAllObjects];[_ready broadcast];}[_ready unlock];}
- (void)stop{[_ready lock];[_late removeAllObjects];_active=NO;_readyToPlay=NO;_primary=nil;_sourceHeights=@[];_epoch=NSUUID.UUID.UUIDString;[_resources removeAllObjects];[_identifiers removeAllObjects];[_playlistLinks removeAllObjects];[_playlistTimes removeAllObjects];[_inflight removeAllObjects];[_retiredLinks removeAllObjects];[_selectedPlaylists removeAllObjects];[_pending removeAllObjects];[_prefetch removeAllObjects];[_cache removeAllObjects];if(_reverse>=0)close(_reverse);_reverse=-1;_reverseConnection=NULL;[_ready broadcast];[_ready unlock];}
- (void)reply:(http_response_t **)response status:(int)code type:(NSString *)type data:(NSData *)data{
    *response=http_response_init("HTTP/1.1",code,code==200?"OK":(code==101?"Switching Protocols":"Request Failed"));
    if(type)http_response_add_header(*response,"Content-Type",type.UTF8String);
    // HTTP/1.1 persistent responses with no body still need an explicit length.
    // Otherwise the sender waits for connection close and /play never completes.
    if(!data.length && code!=101)http_response_add_header(*response,"Content-Length","0");
    http_response_finish(*response,data.bytes,(int)data.length);
}
- (BOOL)handle:(http_request_t *)request connection:(void *)connection socket:(int)socket response:(http_response_t **)response{
    const char *rawMethod=http_request_get_method(request),*rawURL=http_request_get_url(request);
    if(rawMethod && !strcmp(rawMethod,"RESPONSE"))return YES;
    if(!rawURL || !rawMethod)return NO;
    NSString *method=[NSString stringWithUTF8String:rawMethod];NSURLComponents *url=[NSURLComponents componentsWithString:[@"http://receiver" stringByAppendingString:[NSString stringWithUTF8String:rawURL]]];
    NSString *path=url.path;NSSet *paths=[NSSet setWithArray:@[@"/server-info",@"/reverse",@"/play",@"/action",@"/playback-info",@"/scrub",@"/rate",@"/stop",@"/getProperty",@"/setProperty"]];
    if(![paths containsObject:path])return NO;
    int length=0;const char *raw=http_request_get_data(request,&length);if(length<0 || length>4*1024*1024){[self reply:response status:413 type:nil data:nil];return YES;}
    NSData *body=length?[NSData dataWithBytes:raw length:(NSUInteger)length]:[NSData data];NSDictionary *plist=readPlist(body);NSString *session=header(request,"X-Apple-Session-ID");
    NSDictionary *query;NSMutableDictionary *q=[NSMutableDictionary dictionary];for(NSURLQueryItem *item in url.queryItems)if(item.value)q[item.name]=item.value;query=q;
    if([path isEqual:@"/server-info"]){
        [self log:@"MEDIA: 1080p-capable legacy HLS receiver profile requested (AppleTV3,2; media features 0x27B)."];
        // Build 124: with Phone sound on, the sound bit (0x200) is not offered.
        NSDictionary *info=@{@"features":@(SLPhoneSound()?0x7B:0x27B),@"deviceid":self.deviceID?:@"",@"macAddress":self.deviceID?:@"",@"model":@"AppleTV3,2",@"srcvers":@"220.68",@"osBuildVersion":@"12B435",@"protovers":@"1.0",@"vv":@2};
        [self reply:response status:200 type:@"text/x-apple-plist+xml" data:plistData(info)];return YES;
    }
    if([path isEqual:@"/reverse"] && [method isEqual:@"POST"]){
        if(socket<0 || ![header(request,"Upgrade").uppercaseString isEqual:@"PTTH/1.0"]){[self log:@"MEDIA REVERSE REJECTED: missing socket or PTTH upgrade header."];[self reply:response status:400 type:nil data:nil];return YES;}
        [_ready lock];if(_reverse>=0)close(_reverse);_reverse=dup(socket);_reverseConnection=connection;[_ready unlock];
        *response=http_response_init("HTTP/1.1",101,"Switching Protocols");http_response_add_header(*response,"Connection","Upgrade");http_response_add_header(*response,"Upgrade","PTTH/1.0");http_response_finish(*response,NULL,0);
        [self log:@"MEDIA: YouTube AirPlay reverse control channel connected."];return YES;
    }
    if([path isEqual:@"/play"] && [method isEqual:@"POST"]){
        NSString *location=[plist[@"Content-Location"] isKindOfClass:NSString.class]?plist[@"Content-Location"]:nil;
        if(!location){NSString *text=[[NSString alloc]initWithData:body encoding:NSUTF8StringEncoding];for(NSString *line in [text componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet])if([line hasPrefix:@"Content-Location:"])location=[[line substringFromIndex:17] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];}
        NSURL *target=[NSURL URLWithString:location?:@""];
        if(!session.length || session.length>128 || [session rangeOfCharacterFromSet:NSCharacterSet.newlineCharacterSet].location!=NSNotFound || (!webURL(target)&&!virtualURL(target))){[self log:[NSString stringWithFormat:@"MEDIA PLAY REJECTED: session %@, content URL scheme %@, plist keys %@.",session.length?@"present":@"missing",target.scheme?:@"missing",[[plist.allKeys sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "]?:@"none"]];[self reply:response status:400 type:nil data:nil];return YES;}
        [_ready lock];double sinceEnd=_endedAt>0?NSProcessInfo.processInfo.systemUptime-_endedAt:-1;_endedAt=0;[_ready unlock];
        if(sinceEnd>=0&&sinceEnd<120)[self log:[NSString stringWithFormat:@"AUTOPLAY: YouTube sent the next video %.0f s after the last one ended.",sinceEnd]];
        [_ready lock];_active=YES;_readyToPlay=NO;_paused=NO;_position=0;_duration=0;_heartbeat=0;_rate=1;_command=0;_commandKind=@"rate";_seekPosition=0;_start=MAX(0,[plist[@"Start-Position-Seconds"] doubleValue]);_fraction=MAX(0,MIN(1,[plist[@"Start-Position"] doubleValue]));_error=nil;_eventState=@"loading";_appleSession=session;_sourceHeights=@[];_primary=target.absoluteString;_uuid=[plist[@"uuid"] isKindOfClass:NSString.class]?plist[@"uuid"]:NSUUID.UUID.UUIDString;_epoch=NSUUID.UUID.UUIDString;[_resources removeAllObjects];[_identifiers removeAllObjects];[_playlistLinks removeAllObjects];[_playlistTimes removeAllObjects];[_inflight removeAllObjects];[_retiredLinks removeAllObjects];[_selectedPlaylists removeAllObjects];[_cache removeAllObjects];[_pending removeAllObjects];[_prefetch removeAllObjects];[_warm removeAllObjects];[_warming removeAllObjects];[_warmTargets removeAllObjects];_warmBytes=0;_warmLogged=NO;[_ready broadcast];[_ready unlock];
        [self reply:response status:200 type:nil data:nil];
        [self log:@"MEDIA PLAY REQUEST: native video-only handoff received. Open the hotspot viewer; its video player will show only the playing media."];
        SLCurrentCast=self;if(!virtualURL(target)&&[SLMediaKind(target.absoluteString) isEqual:@"file"])[MediaCast prefetchFile:target.absoluteString];
        if(!virtualURL(target))[self log:[NSString stringWithFormat:@"MEDIA SOURCE: a web video from %@ was handed over, kind %@ (not YouTube's playlist hand-over).",target.host?:@"?",SLMediaKind(target.absoluteString)]];
        [self sendEvent:@{@"category":@"video",@"state":@"loading"} session:session];if(virtualURL(target))[self requestURL:target.absoluteString];return YES;
    }
    if([path isEqual:@"/action"] && [method isEqual:@"POST"]){
        NSDictionary *params=[plist[@"params"] isKindOfClass:NSDictionary.class]?plist[@"params"]:@{};
        NSString *type=plist[@"type"];
        if([type isEqual:@"unhandledURLResponse"]){
            NSString *location=[params[@"FCUP_Response_URL"] isKindOfClass:NSString.class]?params[@"FCUP_Response_URL"]:nil;NSData *data=[params[@"FCUP_Response_Data"] isKindOfClass:NSData.class]?params[@"FCUP_Response_Data"]:nil;
            [_ready lock];NSNumber *expected=location?_pending[location]:nil;BOOL valid=[session isEqual:_appleSession] && expected && [expected isEqual:params[@"FCUP_Response_RequestID"]];
            // Build 95: YouTube in the background often answers a playlist request just after the
            // 12 s timeout. Keep that late answer (same session and request) instead of rejecting it,
            // so the car's next try gets it at once instead of waiting through the same timeout again.
            // Build 157: remember EVERY timed-out request of this video, not only the last one, so an answer that
            // arrives after a second try was already sent is used too (log showed REJECTED + 12 s waits on video switch).
            NSNumber *answerID=[params[@"FCUP_Response_RequestID"] isKindOfClass:NSNumber.class]?params[@"FCUP_Response_RequestID"]:nil;
            // Build 158: never let an OLD late answer replace a NEWER playlist already received (YouTube's
            // playlists grow while you watch; an older copy is shorter and could make the car think the video ended).
            NSUInteger newestKept=[_cache[location][@"req"] unsignedIntegerValue];
            BOOL late=!valid && location && answerID && [session isEqual:_appleSession] && [_late[location] containsObject:answerID] && answerID.unsignedIntegerValue>newestKept;if(late){valid=YES;[_late removeObjectForKey:location];}
            if(valid){NSInteger code=params[@"FCUP_Response_StatusCode"]?[params[@"FCUP_Response_StatusCode"] integerValue]:200;
                // Some YouTube FCUP completions use status 0 for a delivered
                // playlist. Promote only a validated HLS body, never an empty,
                // non-playlist, or actual HTTP failure response.
                code=SLFCUPPlaylistStatus(code,data);
                _cache[location]=@{@"data":data?:[NSData data],@"code":@(code),@"time":@(NSProcessInfo.processInfo.systemUptime),@"req":answerID?:@0};[_pending removeObjectForKey:location];[_ready broadcast];}[_ready unlock];
            [self reply:response status:valid?200:409 type:nil data:nil];if(!valid)[self log:@"MEDIA PLAYLIST RESPONSE REJECTED: session, URL, or request ID did not match an outstanding request."];if(valid){[self log:[NSString stringWithFormat:@"MEDIA PLAYLIST RESPONSE: %lu bytes received; sender status %@. Status 0 requires a valid HLS playlist.",(unsigned long)data.length,params[@"FCUP_Response_StatusCode"]?:@200]];[self recordSourceHeights:data location:location epoch:nil];[self prefetchChildren:data base:location];[self warmSegments:data location:location];[self drivePrefetch];}return YES;
        }
        if([type isEqual:@"playlistRemove"]){[_ready lock];NSDictionary *item=[params[@"item"] isKindOfClass:NSDictionary.class]?params[@"item"]:@{};if([session isEqual:_appleSession] && [item[@"uuid"] isEqual:_uuid]){_active=NO;_readyToPlay=NO;[_ready broadcast];}[_ready unlock];[self reply:response status:200 type:nil data:nil];return YES;}
        [self reply:response status:501 type:nil data:nil];[self log:@"MEDIA: sender requested an unsupported playlist action. Copy test log if playback stops here."];return YES;
    }
    if([path isEqual:@"/playback-info"]){
        [_ready lock];double duration=_duration,position=_position;BOOL ready=_readyToPlay,active=_active;double rate=_paused?0:_rate;[_ready unlock];
        if(!active&&SLAutoNext()){[self reply:response status:200 type:@"text/x-apple-plist+xml" data:plistData(@{})];return YES;}
        NSDictionary *info=@{@"duration":@(duration),@"position":@(position),@"rate":@(rate),@"readyToPlay":@(ready),@"playbackBufferEmpty":@(!ready),@"playbackBufferFull":@(ready),@"playbackLikelyToKeepUp":@(ready),@"loadedTimeRanges":@[@{@"start":@(position),@"duration":@(MAX(0,duration-position))}],@"seekableTimeRanges":@[@{@"start":@0,@"duration":@(duration)}]};[self reply:response status:200 type:@"text/x-apple-plist+xml" data:plistData(info)];return YES;
    }
    if([path isEqual:@"/scrub"]){
        [_ready lock];if([method isEqual:@"POST"] && query[@"position"]){double value=[query[@"position"] doubleValue];if(isfinite(value) && value>=0){_seekPosition=value;_commandKind=@"seek";_command++;}}
        NSData *result=[[NSString stringWithFormat:@"duration: %.6f\nposition: %.6f\n",_duration,_position] dataUsingEncoding:NSUTF8StringEncoding];[_ready unlock];[self reply:response status:200 type:@"text/parameters" data:result];return YES;
    }
    if([path isEqual:@"/rate"]&&[query[@"value"] doubleValue]==0&&SLKeepPlaying()){[self reply:response status:200 type:nil data:nil];[self log:[NSString stringWithFormat:@"KEEP PLAYING: YouTube sent a pause and it was ignored, the car plays on (%@). To pause, use the pause button in ScreenLink.",SLOtherSound()]];return YES;}
    if([path isEqual:@"/rate"]){[_ready lock];double rate=[query[@"value"] doubleValue];_paused=rate==0;_rate=_paused?0:1;_commandKind=@"rate";_command++;[_ready unlock];[self reply:response status:200 type:nil data:nil];return YES;}
    if([path isEqual:@"/stop"]&&SLKeepPlaying()){[_ready lock];BOOL playing=_active;[_ready unlock];if(playing){[self reply:response status:200 type:nil data:nil];[self log:[NSString stringWithFormat:@"KEEP PLAYING: YouTube sent a stop and it was ignored, the car plays this video to its end (%@). A new video from YouTube replaces it. To stop, use Disconnect all.",SLOtherSound()]];return YES;}}
    if([path isEqual:@"/stop"]){[_ready lock];_active=NO;_readyToPlay=NO;_command++;[_ready broadcast];[_ready unlock];[self reply:response status:200 type:nil data:nil];[self log:@"MEDIA: sender stopped native playback."];return YES;}
    [self reply:response status:200 type:@"text/x-apple-plist+xml" data:plistData(@{@"errorCode":@0})];return YES;
}
// ---------- Build 149: read-ahead store ----------
// Called with _ready locked. A new video (new epoch) empties the store.
- (void)aheadResetIfNeeded {
    if([_aheadEpoch isEqual:_epoch])return;
    NSString *old=_aheadEpoch;_aheadEpoch=_epoch;[_pieceLists removeAllObjects];[_pieceAt removeAllObjects];[_ahead removeAllObjects];[_aheadFront removeAllObjects];[_aheadActive removeAllObjects];[_aheadLoading removeAllObjects];_aheadBytes=0;[_slowRatios removeAllObjects];_slowWarned=NO;
    if(old.length){NSString *folder=[SLAheadFolder() stringByAppendingPathComponent:old];dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{[NSFileManager.defaultManager removeItemAtPath:folder error:nil];});}
}
// Remember the order and length of the pieces of a media playlist (not a master list, not byte ranges).
- (void)notePieces:(NSString *)text base:(NSURL *)base location:(NSString *)location epoch:(NSString *)epoch {
#if !SL_BROADCAST_EXTENSION
    if([text containsString:@"#EXT-X-STREAM-INF"]||[text containsString:@"#EXT-X-BYTERANGE"]||![text containsString:@"#EXTINF"])return;
    NSMutableArray *pieces=[NSMutableArray array];double seconds=-1;
    for(NSString *raw in [text componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]){NSString *line=[raw stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];if(!line.length)continue;
        if([line hasPrefix:@"#EXTINF:"]){seconds=[[line substringFromIndex:8] doubleValue];continue;}
        if([line hasPrefix:@"#"])continue;
        NSURL *piece=[NSURL URLWithString:line relativeToURL:base].absoluteURL;if(piece&&webURL(piece)&&seconds>0)[pieces addObject:@[piece.absoluteString,@(seconds)]];seconds=-1;}
    if(pieces.count<2)return;
    [_ready lock];
    if([epoch isEqual:_epoch]){[self aheadResetIfNeeded];
        if(!_pieceLists[location]){_pieceLists[location]=pieces;[pieces enumerateObjectsUsingBlock:^(NSArray *piece,NSUInteger i,BOOL *stop){self->_pieceAt[piece[0]]=@[location,@(i)];}];}}
    [_ready unlock];
#endif
}
- (NSMutableURLRequest *)pieceRequest:(NSURL *)url {
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:url];[request setValue:@"AppleCoreMedia/1.0 ScreenLink" forHTTPHeaderField:@"User-Agent"];
    {Class provider=NSClassFromString(@"SLMediaHeaders");NSDictionary *more=provider&&url.host.length?[(id<SLMediaHeadersAPI>)provider headersForHost:url.host]:nil;if([more isKindOfClass:NSDictionary.class])for(NSString *name in more)if([more[name] isKindOfClass:NSString.class])[request setValue:more[name] forHTTPHeaderField:name];}
    return request;
}
// The car asked for `pieceURL`: keep downloading the pieces after it, up to about 3 minutes ahead.
- (void)aheadAfter:(NSString *)pieceURL {
#if !SL_BROADCAST_EXTENSION
    NSMutableArray *start=[NSMutableArray array];NSString *epoch;
    [_ready lock];
    [self aheadResetIfNeeded];epoch=_epoch;
    NSArray *pos=_pieceAt[pieceURL];
    if(pos&&_active){
        NSString *list=pos[0];NSInteger index=[pos[1] integerValue];NSArray *pieces=_pieceLists[list];
        if(index>[_aheadFront[list] integerValue]||!_aheadFront[list])_aheadFront[list]=@(index);
        NSInteger front=[_aheadFront[list] integerValue];
        // Throw away pieces the car has already played (keep 3 behind for a quick reconnect).
        for(NSInteger i=0;i<front-3&&i<(NSInteger)pieces.count;i++){NSString *url=pieces[i][0];NSString *path=_ahead[url];if(path){unsigned long long size=[[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil] fileSize];_aheadBytes-=(long long)size;[_ahead removeObjectForKey:url];[NSFileManager.defaultManager removeItemAtPath:path error:nil];}}
        double seconds=0;NSInteger active=[_aheadActive[list] integerValue];
        for(NSInteger i=front+1;i<(NSInteger)pieces.count&&seconds<SLAheadSeconds&&active+(NSInteger)start.count<SLAheadParallel&&_aheadBytes<SLAheadBudget;i++){
            NSString *url=pieces[i][0];seconds+=[pieces[i][1] doubleValue];
            if(_ahead[url]||[_aheadLoading containsObject:url]||_warm[url]||[_warming containsObject:url])continue;
            [_aheadLoading addObject:url];[start addObject:@[url,list]];}
        _aheadActive[list]=@(active+(NSInteger)start.count);
    }
    [_ready unlock];
    for(NSArray *job in start){NSString *url=job[0],*list=job[1];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
            NSDictionary *download=SLBoundedDownload([self pieceRequest:[NSURL URLWithString:url]],32*1024*1024);NSData *body=download[@"data"];NSInteger code=[download[@"code"] integerValue];
            NSString *path=nil;
            [self noteDownload:url ms:[download[@"ms"] integerValue]/SLAheadParallel bytes:body.length];   // 3 run at once: count the shared speed
            if(code==200&&body.length){NSString *folder=[SLAheadFolder() stringByAppendingPathComponent:epoch];[NSFileManager.defaultManager createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:nil];
                [self->_ready lock];NSUInteger n=++self->_aheadFiles;[self->_ready unlock];
                path=[folder stringByAppendingPathComponent:[NSString stringWithFormat:@"piece-%lu",(unsigned long)n]];if(![body writeToFile:path atomically:NO])path=nil;}
            [self->_ready lock];
            [self->_aheadLoading removeObject:url];self->_aheadActive[list]=@(MAX(0,[self->_aheadActive[list] integerValue]-1));
            BOOL current=[epoch isEqual:self->_epoch]&&[epoch isEqual:self->_aheadEpoch];
            if(path&&current){self->_ahead[url]=path;self->_aheadBytes+=(long long)body.length;}else if(path)[NSFileManager.defaultManager removeItemAtPath:path error:nil];
            NSArray *pieces=self->_pieceLists[list];NSInteger front=[self->_aheadFront[list] integerValue];NSString *frontURL=current&&front<(NSInteger)pieces.count?pieces[front][0]:nil;
            [self->_ready broadcast];[self->_ready unlock];
            if(frontURL&&path)[self aheadAfter:frontURL];
        });}
#endif
}
// Seconds of the playing video stored on the phone after the piece the car asked for last (the largest list).
- (NSInteger)aheadSecondsLocked {
    double best=0;
    for(NSString *list in _aheadFront){NSArray *pieces=_pieceLists[list];double seconds=0;
        for(NSInteger i=[_aheadFront[list] integerValue]+1;i<(NSInteger)pieces.count;i++){if(!_ahead[pieces[i][0]])break;seconds+=[pieces[i][1] doubleValue];}
        best=MAX(best,seconds);}
    return (NSInteger)best;
}
// Build 149: is the internet too slow for the chosen quality? (download time / playing time of the last pieces)
- (void)noteDownload:(NSString *)url ms:(NSInteger)ms bytes:(NSUInteger)bytes {
    [_ready lock];NSArray *pos=_pieceAt[url];double seconds=pos?[_pieceLists[pos[0]][[pos[1] integerValue]][1] doubleValue]:0;BOOL warn=NO;double ratio=0;
    if(seconds>0&&bytes>512*1024){[_slowRatios addObject:@(ms/1000.0/seconds)];while(_slowRatios.count>3)[_slowRatios removeObjectAtIndex:0];
        for(NSNumber *r in _slowRatios)ratio+=r.doubleValue;ratio/=_slowRatios.count;
        warn=!_slowWarned&&_slowRatios.count==3&&ratio>1.3&&self.warmHeight>=1440;if(warn)_slowWarned=YES;}
    [_ready unlock];
    if(warn)[self log:[NSString stringWithFormat:@"INTERNET TOO SLOW FOR %@: each piece takes %.1fx longer to download than to play. Auto quality (or 1080p) is about 4 times lighter.",self.warmHeight>=2160?@"4K":@"1440p",ratio]];
}
- (NSDictionary *)resource:(NSString *)identifier range:(NSString *)range{
    [_ready lock];NSString *location=_resources[identifier],*epoch=_epoch;
    if(location){
        _inflight[identifier]=@([_inflight[identifier] unsignedIntegerValue]+1);
        for(NSString *owner in _playlistLinks)if([_playlistLinks[owner] containsObject:identifier]){
            _playlistTimes[owner]=@(NSProcessInfo.processInfo.systemUptime);
            if(![owner isEqual:_primary]){[_selectedPlaylists removeObject:owner];[_selectedPlaylists addObject:owner];while(_selectedPlaylists.count>4)[_selectedPlaylists removeObjectAtIndex:0];}
        }
    }
    [_ready unlock];if(!location)return @{@"code":@404};
    @try {
    NSURL *url=[NSURL URLWithString:location];NSData *data=nil;NSInteger code=200;NSString *mime=nil,*contentRange=nil;
    if(virtualURL(url)){
        [_ready lock];NSDictionary *cached=_cache[location];BOOL fresh=cached && ([cached[@"code"] integerValue]==200) && (stablePlaylist(cached[@"data"]) || NSProcessInfo.processInfo.systemUptime-[cached[@"time"] doubleValue]<2);[_ready unlock];
        if(!fresh)[self requestURL:location];
        [_ready lock];NSDate *deadline=[NSDate dateWithTimeIntervalSinceNow:15];while([epoch isEqual:_epoch] && _active && _pending[location])if(![_ready waitUntilDate:deadline])break;
        cached=[epoch isEqual:_epoch]?_cache[location]:nil;data=cached[@"data"];code=cached?[cached[@"code"] integerValue]:504;// requestURL owns the shared request lifetime. A timed-out browser/PiP waiter
        // must not cancel another waiter or a new epoch request for the same URL.
        [_ready unlock];mime=@"application/vnd.apple.mpegurl";
    }else if(webURL(url)){
        // Build 149: the read-ahead store. Start loading the pieces after this one, and answer from phone
        // storage when this piece is already there (or is being loaded right now: wait for it, no double download).
        NSData *stored=nil;
        if(!range.length){[self aheadAfter:location];
            [_ready lock];NSDate *limit=[NSDate dateWithTimeIntervalSinceNow:30];while([epoch isEqual:_epoch]&&[_aheadLoading containsObject:location])if(![_ready waitUntilDate:limit])break;
            NSString *path=[epoch isEqual:_epoch]?_ahead[location]:nil;[_ready unlock];
            if(path)stored=[NSData dataWithContentsOfFile:path options:NSDataReadingMappedIfSafe error:nil];}
        // Build 114: a piece the phone downloaded early (or is still downloading: wait for it rather than
        // downloading the same piece twice). Only whole-piece requests; ranges take the normal path.
        NSDictionary *warm=nil;
        if(!range.length){[_ready lock];NSDate *limit=[NSDate dateWithTimeIntervalSinceNow:8];while([epoch isEqual:_epoch]&&[_warming containsObject:location])if(![_ready waitUntilDate:limit])break;
            warm=[epoch isEqual:_epoch]?_warm[location]:nil;if(warm){[_warm removeObjectForKey:location];_warmBytes-=(NSInteger)[warm[@"data"] length];}[_ready unlock];}
        // Build 122: the whole file is on the phone: answer the whole thing or the asked byte range from memory.
        NSData *whole=SLWholeFile(location);
        if(whole){mime=@"video/mp4";long long first=0,last=(long long)whole.length-1;
            if([range hasPrefix:@"bytes="]){NSArray<NSString *> *ends=[[range substringFromIndex:6] componentsSeparatedByString:@"-"];
                if(ends.count==2&&[ends[0] length]){first=ends[0].longLongValue;if([ends[1] length])last=MIN(last,ends[1].longLongValue);}
                else if(ends.count==2&&[ends[1] length]){first=MAX(0,(long long)whole.length-ends[1].longLongValue);}
                if(first<0||first>last)return @{@"code":@416};
                data=[whole subdataWithRange:NSMakeRange((NSUInteger)first,(NSUInteger)(last-first+1))];code=206;contentRange=[NSString stringWithFormat:@"bytes %lld-%lld/%lu",first,last,(unsigned long)whole.length];
            }else{data=whole;code=200;}
        }else if(stored.length){data=stored;code=200;mime=@"video/mp2t";}else if(warm){data=warm[@"data"];code=200;mime=warm[@"mime"];}else{
        NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:url];[request setValue:@"AppleCoreMedia/1.0 ScreenLink" forHTTPHeaderField:@"User-Agent"];
        // Build 111 (TikTok test): TikTok only answers downloads that carry its page's referer, browser name and login.
        // SLMediaHeaders returns nothing for every other host, so YouTube downloads are exactly as before.
        {Class provider=NSClassFromString(@"SLMediaHeaders");NSDictionary *more=provider&&url.host.length?[(id<SLMediaHeadersAPI>)provider headersForHost:url.host]:nil;if([more isKindOfClass:NSDictionary.class])for(NSString *name in more)if([more[name] isKindOfClass:NSString.class])[request setValue:more[name] forHTTPHeaderField:name];}
        if(range.length<128 && [range hasPrefix:@"bytes="] && [range rangeOfCharacterFromSet:NSCharacterSet.newlineCharacterSet].location==NSNotFound)[request setValue:range forHTTPHeaderField:@"Range"];
#if SL_BROADCAST_EXTENSION
        NSUInteger budget=6*1024*1024;
#else
        NSUInteger budget=32*1024*1024;
#endif
        NSDictionary *download=SLBoundedDownload(request,budget);data=download[@"data"];code=[download[@"code"] integerValue];mime=download[@"mime"];contentRange=download[@"range"];if(!range.length&&code==200)[self noteDownload:location ms:[download[@"ms"] integerValue] bytes:data.length];
        // Build 118: say so when the internet side was slow, needed another try, or failed.
        {NSInteger ms=[download[@"ms"] integerValue],tries=[download[@"tries"] integerValue];BOOL good=code>=200&&code<300&&data.length;
         if(ms>=3000||tries>1||!good)[self log:[NSString stringWithFormat:@"MEDIA PIECE %@: internet to phone took %.1f s, %ld %@, %lu KB%@. This is the download from the video site, not the car link.",good?(tries>1?@"RECOVERED":@"SLOW"):@"FAILED",ms/1000.0,(long)tries,tries==1?@"try":@"tries",(unsigned long)(data.length/1024),download[@"why"]?[@", reason: " stringByAppendingString:download[@"why"]]:@""]];}}
    }else return @{@"code":@400};
    if(code<200 || code>=300 || !data.length){[self log:[NSString stringWithFormat:@"MEDIA RESOURCE FAILED: HTTP %ld from %@, %lu bytes. No signed URLs are included in this log.",(long)code,url.host?:@"sender",(unsigned long)data.length]];return @{@"code":@(code>=400?code:502)};}
    NSString *text=[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding];
    if([text hasPrefix:@"#EXTM3U"]){
        [self recordSourceHeights:data location:location epoch:epoch];
        [self notePieces:text base:url location:location epoch:epoch];
        NSInteger rewriteCode;NSString *rewritten=[self rewrite:text base:url owner:location epoch:epoch code:&rewriteCode];
        if(!rewritten)return @{@"code":@(rewriteCode)};
        data=[rewritten dataUsingEncoding:NSUTF8StringEncoding];mime=@"application/vnd.apple.mpegurl";
    }
    [_ready lock];BOOL current=[epoch isEqual:_epoch];[_ready unlock];if(!current)return @{@"code":@410};
    NSMutableDictionary *result=[@{@"code":@(code),@"data":data,@"mime":mime?:@"application/octet-stream"} mutableCopy];if(contentRange)result[@"range"]=contentRange;return result;
    } @finally {
        [_ready lock];if([epoch isEqual:_epoch]){NSUInteger n=[_inflight[identifier] unsignedIntegerValue];if(n>1)_inflight[identifier]=@(n-1);else [_inflight removeObjectForKey:identifier];}[_ready unlock];
    }
}
@end
