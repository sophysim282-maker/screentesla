#import <UIKit/UIKit.h>
#import <AudioToolbox/AudioToolbox.h>
#import <ifaddrs.h>
#import <arpa/inet.h>
#import "Receiver.h"
#import "BoundedDownload.h"
#import "FloatingPreview.h"
#import "YouTubePiP.h"
#import "BackgroundSession.h"
#import "LocalVPN.h"
#import "ScreenLinkHomeView.h"
#import "SLDisconnectFlow.h"
#import "SLWidgetRoute.h"
#import "RTCPrototypeController.h"
#import "SLMediaController.h"
#import <ReplayKit/ReplayKit.h>
#import <Network/Network.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "IdentityStore.h"
#import "StreamNotifier.h"
// Swift class has an explicit Objective-C runtime name; no generated header.
// Build 161: waiting music through the phone / Bluetooth (Maps/WaitingPhoneMusic.swift).
@protocol SLWaitingPhoneMusicAPI
+ (id)shared;
- (void)setSharing:(BOOL)on;
@end
static void SLPhoneMusicSharing(BOOL on){Class<SLWaitingPhoneMusicAPI> music=(Class<SLWaitingPhoneMusicAPI>)NSClassFromString(@"SLWaitingPhoneMusic");if(music)[[music shared] setSharing:on];}
@protocol SLSessionDisconnectAPI
- (void)stopForDisconnectAll;
@end
@protocol SLPendingWidgetAPI
- (void)cancelPendingWidgetAction;
@end
// Build 87: ScreenLink Maps (Swift) — Car Maps navigation inside ScreenLink.
@protocol SLMapsLauncherAPI
+ (UIViewController *)mapsController;
@end
@protocol SLWidgetActivityAPI
+ (void)updateStatus:(NSString *)status running:(BOOL)running;
+ (void)finish;
+ (NSString *)widgetDiagnostics;
@end
static void SLActivityStatus(NSString *status, BOOL running) {
 Class cls=NSClassFromString(@"SLWidgetActivity");
 if([cls respondsToSelector:@selector(updateStatus:running:)])[(id<SLWidgetActivityAPI>)cls updateStatus:status running:running];
}
static void SLActivityFinish(void) {
 Class cls=NSClassFromString(@"SLWidgetActivity");
 if([cls respondsToSelector:@selector(finish)])[(id<SLWidgetActivityAPI>)cls finish];
}
// Build 105: Maps/KeepAwake.swift, reached by name like the other Swift parts.
// Build 111 (TikTok test): Maps/TikTokBrowser.swift.
@protocol SLTikTokLauncherAPI
+ (UIViewController *)controller;
+ (void)setLog:(void (^)(NSString *))block;
@end
// Build 115: Maps/WaitingScreen.swift.
@protocol SLWaitingLauncherAPI
+ (UIViewController *)controller;
@end
@protocol SLWaitingHomeAPI
+ (NSString *)summary;
+ (NSInteger)versionNumber;
+ (NSData *)firstPicture;
@end
@protocol SLKeepAwakeAPI
+ (void)start;
+ (void)stop;
+ (NSString *)problem;
+ (void)setLog:(void (^)(NSString *))block;
@end
@interface Controller : UIViewController <NSNetServiceBrowserDelegate,UIDocumentPickerDelegate> { CVPixelBufferRef _lastPixel; }
@property(nonatomic,strong) Receiver *receiver;
@property(nonatomic,strong) NSNetServiceBrowser *networkProbe;
@property(nonatomic,strong) LocalVPN *vpn;
@property(nonatomic,strong) RPSystemBroadcastPickerView *broadcastPicker;
@property(nonatomic,strong) NSTimer *broadcastTimer;
@property(nonatomic) BOOL broadcastArmed;
@property(nonatomic) BOOL broadcastChecking;
@property(nonatomic,copy) NSString *broadcastToken;
@property(nonatomic,copy) NSString *lastBroadcastLine;
@property(nonatomic,copy) NSString *localViewerRequestID;
@property(nonatomic,strong) UIAlertController *approvalPopup;
@property(nonatomic,copy) NSString *approvalPopupForID;
@property(nonatomic) BOOL quickStartPending;
@property(nonatomic) BOOL youtubePiPRequested;
@property(nonatomic) BOOL broadcastYouTubeOnly;
@property(nonatomic) BOOL mediaOnlyRestarting;
@property(nonatomic) NSUInteger mediaStartGeneration;
@property(nonatomic,strong) UILabel *localViewerStatus;
@property(nonatomic,strong) UIButton *localViewerApprove,*localViewerReject;
@property(nonatomic,strong) UITextView *text;
@property(nonatomic,strong) FloatingPreview *preview;
@property(nonatomic,strong) YouTubePiP *youtubePiP;
@property(nonatomic,strong) BackgroundSession *session;
@property(nonatomic,strong) UIView *previewSlot;
@property UIBackgroundTaskIdentifier backgroundTask;
@property(nonatomic,strong) UISegmentedControl *discoveryMode;
@property(nonatomic,strong) UISegmentedControl *videoProfile;
@property(nonatomic,strong) UILabel *bookmark;
@property(nonatomic,strong) UIScrollView *developerScroll;
@property(nonatomic,strong) UIStackView *developerStack;
@property(nonatomic,strong) ScreenLinkHomeView *dashboard;
@property(nonatomic,strong) NSArray<NSLayoutConstraint *> *previewConstraints;
@property(nonatomic,strong) SLDisconnectFlow *disconnectFlow;
@property(nonatomic) BOOL keepAwakeLogged;
@property(nonatomic) NSInteger homeWaitingVersion;
@property(nonatomic) BOOL homeWaitingLoaded;
@property(nonatomic) BOOL mapsChoiceShown;
@property(nonatomic) NSTimeInterval carStuckSince,lastCarFix;
// Build 106: status light, background self-repair and internet watch.
@property(nonatomic,strong) NSTimer *healthTimer;
@property(nonatomic) NSInteger vpnMissingChecks;
@property(nonatomic) NSTimeInterval lastVPNRepair;
@property(nonatomic) BOOL internetLost;
@property(nonatomic,strong) nw_path_monitor_t internetMonitor;
@property(nonatomic) BOOL userDisconnected,disconnectNeedsAttention,autoStartDone;
@property(nonatomic) NSUInteger previewIndex;
@property(nonatomic,strong) NSURLSession *disconnectSession;
@property(nonatomic,copy) NSString *homeFailure;
@property(nonatomic) NSUInteger soundOnlyCheck;
@property(nonatomic) BOOL carLeftWarned;
@property(nonatomic) BOOL carAway;
@property(nonatomic) NSTimeInterval carLostSince,deepFixAt;
@property(nonatomic) double tripStart,tripLastActive;
@property(nonatomic,strong) NSMutableDictionary *tripMarks;
@property(nonatomic) BOOL tripDone,tripHotspot;
@property(nonatomic,strong) NSFileHandle *savedLog;
@property(nonatomic) NSTimeInterval carWarmAt;
@property(nonatomic) BOOL discoveryPolicyDenied;
@end
@implementation Controller
- (void)viewDidLoad {
    [super viewDidLoad];self.view.backgroundColor=UIColor.systemBackgroundColor;dispatch_async(dispatch_get_main_queue(),^{[self tripBegin:@"ScreenLink started"];[self tripMark:@"app"];});
    self.backgroundTask=UIBackgroundTaskInvalid;self.userDisconnected=[NSUserDefaults.standardUserDefaults boolForKey:@"manualDisconnected"];self.disconnectFlow=[SLDisconnectFlow new];
    UIStackView *stack=[UIStackView new];stack.axis=UILayoutConstraintAxisVertical;stack.spacing=6;stack.translatesAutoresizingMaskIntoConstraints=NO;
    UIScrollView *scroll=[UIScrollView new];self.developerScroll=scroll;self.developerStack=stack;scroll.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:scroll];[NSLayoutConstraint activateConstraints:@[[scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],[scroll.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],[scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]]];[scroll addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[[stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:8],[stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-8],[stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:16],[stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-16],[stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32]]];
    UILabel *title=[UILabel new];title.text=[NSString stringWithFormat:@"ScreenLink · %@ / %@",NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"]?:@"?",NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]?:@"?"];title.font=[UIFont boldSystemFontOfSize:21];[stack addArrangedSubview:title];
    self.bookmark=[UILabel new];self.bookmark.font=[UIFont monospacedSystemFontOfSize:14 weight:UIFontWeightMedium];self.bookmark.numberOfLines=0;self.bookmark.text=@"Connect your Mac to the hotspot, then start receiver.";[stack addArrangedSubview:self.bookmark];
    UILabel *help=[UILabel new];help.numberOfLines=0;help.font=[UIFont systemFontOfSize:13];help.text=@"YouTube: enable Personal Hotspot, tap Start YouTube · no recording, then choose ScreenLink in YouTube AirPlay. No screen broadcast or automatic PiP is started. Background time is controlled by iOS.";[stack addArrangedSubview:help];
    self.discoveryMode=[[UISegmentedControl alloc]initWithItems:@[@"iPhone VPN",@"Mac VPN",@"Native"]];
    id savedMode=[NSUserDefaults.standardUserDefaults objectForKey:@"discoveryMode"];
    NSInteger mode=savedMode?[savedMode integerValue]:SLDiscoveryPhoneVPN;
    self.discoveryMode.selectedSegmentIndex=2-MAX(0,MIN(2,mode));
    [self.discoveryMode addTarget:self action:@selector(discoveryChanged) forControlEvents:UIControlEventValueChanged];
    [stack addArrangedSubview:self.discoveryMode];
    self.videoProfile=[[UISegmentedControl alloc]initWithItems:@[@"Fast JPEG",@"Balanced JPEG",@"Sharp JPEG"]];
    id savedProfile=[NSUserDefaults.standardUserDefaults objectForKey:@"videoProfile"];
    self.videoProfile.selectedSegmentIndex=savedProfile?MAX(0,MIN(2,[savedProfile integerValue])):SLVideoFast;
    [self.videoProfile addTarget:self action:@selector(profileChanged) forControlEvents:UIControlEventValueChanged];
    [stack addArrangedSubview:self.videoProfile];
    self.previewSlot=[UIView new];self.previewSlot.backgroundColor=UIColor.blackColor;
    NSLayoutConstraint *previewHeight=[self.previewSlot.heightAnchor constraintEqualToConstant:100];previewHeight.priority=750;previewHeight.active=YES;
    [stack addArrangedSubview:self.previewSlot];
    self.broadcastPicker=[[RPSystemBroadcastPickerView alloc]initWithFrame:CGRectMake(0,0,50,50)];self.broadcastPicker.showsMicrophoneButton=NO;self.broadcastPicker.hidden=YES;[self.broadcastPicker.heightAnchor constraintEqualToConstant:50].active=YES;[stack addArrangedSubview:self.broadcastPicker];
    NSArray *labels=@[@"Import website certificate",@"Start YouTube · no recording",@"Start YouTube + PiP · no recording",@"Check Home Screen widget",@"Maps + YouTube · screen broadcast",@"Copy YouTube website link",@"Maps + YouTube · website",@"WebRTC moving-video test",@"Maps + YouTube · prepare screen broadcast",@"Start YouTube video-only",@"Start receiver",@"Copy viewer link",@"Start background session (iOS controlled)",@"Start floating preview",@"Show browser links",@"Copy trip log (last 3 trips)",@"Copy test log",@"Refresh discovery",@"Stop sharing"];
    NSArray *actions=@[NSStringFromSelector(@selector(importWebsiteCertificate)),NSStringFromSelector(@selector(startYouTubeNoRecording)),NSStringFromSelector(@selector(startYouTubePiP)),NSStringFromSelector(@selector(widgetDiagnostics)),NSStringFromSelector(@selector(quickStart)),NSStringFromSelector(@selector(youtubeOnlyWebsite)),NSStringFromSelector(@selector(youtubeWebsite)),NSStringFromSelector(@selector(rtcPrototype)),NSStringFromSelector(@selector(prepareBroadcast)),NSStringFromSelector(@selector(startMedia)),NSStringFromSelector(@selector(start)),NSStringFromSelector(@selector(copyViewer)),NSStringFromSelector(@selector(startSession)),NSStringFromSelector(@selector(startFloating)),NSStringFromSelector(@selector(links)),NSStringFromSelector(@selector(copyTripLog)),NSStringFromSelector(@selector(copyLog)),NSStringFromSelector(@selector(refreshDiscovery)),NSStringFromSelector(@selector(stop))];
    for(NSUInteger i=0;i<labels.count;i++) {
        UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];[button setTitle:labels[i] forState:UIControlStateNormal];[button.heightAnchor constraintEqualToConstant:34].active=YES;
        [button addTarget:self action:NSSelectorFromString(actions[i]) forControlEvents:UIControlEventTouchUpInside];[stack addArrangedSubview:button];
    }
    UIStackView *vpnRow=[UIStackView new];vpnRow.axis=UILayoutConstraintAxisHorizontal;vpnRow.distribution=UIStackViewDistributionFillEqually;
    for(NSString *name in @[@"Connect built-in VPN",@"Disconnect VPN"]){UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];[button setTitle:name forState:UIControlStateNormal];[button.heightAnchor constraintEqualToConstant:34].active=YES;[button addTarget:self action:[name hasPrefix:@"Connect"]?@selector(connectVPN):@selector(disconnectVPN) forControlEvents:UIControlEventTouchUpInside];[vpnRow addArrangedSubview:button];}
    [stack insertArrangedSubview:vpnRow atIndex:3];
    for(NSString *title in @[@"Experimental virtual-IP probe",@"Route probe status"]){UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];[button setTitle:title forState:UIControlStateNormal];[button.heightAnchor constraintEqualToConstant:34].active=YES;[button addTarget:self action:[title hasPrefix:@"Experimental"]?@selector(startRouteProbe):@selector(routeProbeStatus) forControlEvents:UIControlEventTouchUpInside];[stack addArrangedSubview:button];}
    self.localViewerStatus=[UILabel new];self.localViewerStatus.numberOfLines=0;self.localViewerStatus.font=[UIFont systemFontOfSize:13];self.localViewerStatus.text=@"Local viewer: not connected. HTTPS: https://car.tesla4khmer.com/ ; HTTP fallback: http://3.3.3.3:8080/";[stack addArrangedSubview:self.localViewerStatus];
    for(NSString *name in @[@"Approve local viewer",@"Reject local viewer",@"Disconnect local viewer"]){UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];[button setTitle:name forState:UIControlStateNormal];[button.heightAnchor constraintEqualToConstant:34].active=YES;[button addTarget:self action:[name hasPrefix:@"Approve"]?@selector(approveLocalViewer):([name hasPrefix:@"Reject"]?@selector(rejectLocalViewer):@selector(disconnectLocalViewer)) forControlEvents:UIControlEventTouchUpInside];[stack addArrangedSubview:button];if([name hasPrefix:@"Approve"]){self.localViewerApprove=button;button.enabled=NO;}else if([name hasPrefix:@"Reject"]){self.localViewerReject=button;button.enabled=NO;}}
    self.text=[UITextView new];self.text.editable=NO;[self.text.heightAnchor constraintEqualToConstant:230].active=YES;self.text.font=[UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];[stack addArrangedSubview:self.text];
    self.broadcastArmed=[NSUserDefaults.standardUserDefaults boolForKey:@"screenBroadcastArmed"];
    self.receiver=[Receiver new];__weak Controller *weak=self;
    self.vpn=[LocalVPN new];self.vpn.status=^(NSString *message){Controller *owner=weak;if([message hasPrefix:@"Built-in VPN failed"]||[message hasPrefix:@"VPN connection timed out"]||[message hasPrefix:@"VPN extension is missing"])owner.homeFailure=@"Couldn’t connect. Check the iOS VPN prompt or open Developer for details, then try Start again.";[owner append:message];};
    self.receiver.status=^(NSString *message){Controller *owner=weak;if([message hasPrefix:@"AIRPLAY DISCOVERY BLOCKED"])owner.discoveryPolicyDenied=YES;else if([message hasPrefix:@"Local proxy address verified:"])owner.discoveryPolicyDenied=NO;if([message hasPrefix:@"Local HTTPS not started"])owner.homeFailure=[SLIdentityStore hasIdentity]?@"The website certificate can’t be used (expired or wrong). Open Developer → Import website certificate.":@"Website certificate missing. Open Developer → Import website certificate, then pick your earlier ScreenLink IPA.";[owner append:message];};
    self.receiver.preview=^(CVPixelBufferRef pixel){[weak receivedPixel:pixel];};
    self.receiver.videoProfile=self.videoProfile.selectedSegmentIndex;
    self.session=[BackgroundSession new];
    self.session.status=^(NSString *message){[weak append:message];};
    self.session.videoIsLive=^BOOL{return weak.receiver.videoIsLive;};
    self.session.activityChanged=^(BOOL active){Controller *owner=weak;if(!owner)return;if(owner.receiver.mediaOnly&&!owner.youtubePiP.active){owner.localViewerStatus.text=active?@"READY":@"Background session ended. Return to ScreenLink.";SLActivityStatus(active?@"READY":@"Return to ScreenLink",active);}owner.receiver.compressedOnlyInBackground=!owner.preview.active;if(active)[owner endGrace];};
    self.session.ended=^{
        Controller *owner=weak;if(!owner || !owner.receiver.isRunning)return;
        [owner append:@"BACKGROUND RUNTIME ENDED: receiver, viewer link and media session retained. iOS may suspend this app without PiP. Returning to ScreenLink resumes the existing receiver; Start is not required to rebuild it."];
        if(!owner.preview.active&&!owner.youtubePiP.active && UIApplication.sharedApplication.applicationState==UIApplicationStateBackground)[owner beginGrace];
    };
    [self append:@"Version 0.23 / build 179: new Start ScreenLink action in the iPhone Shortcuts app (no link to type). Home → Auto → Start in the car by itself shows 5 easy steps and opens Shortcuts."];
    [self append:@"Version 0.23 / build 178: new Auto line on Home with switches: Open YouTube after Start, Play the next YouTube video, Start when ScreenLink opens, and how to make the iPhone Shortcuts app start ScreenLink when the phone connects to the car."];
    [self append:@"Version 0.23 / build 177: Home uses the Tesla app colours: flat dark grey, a cooler circle around the car and a soft dark teal light under it. Includes build 176."];
    [self append:@"Version 0.23 / build 176: Home on the big screen is one dark background like the Tesla app (no separate left panel); the Now on the car card is a soft highlight. Includes the build 175 widget."];
    [self append:@"Version 0.23 / build 175: widget in the plain dark Tesla style with a bigger car; the big widget is simple: a big car and two rows of buttons (back 10, play, forward 10, sound; Connect, Disconnect, small window, Open)."];
    [self append:@"Version 0.23 / build 174: new Car Player widget in the Tesla app style: dark card, ScreenLink name and progress bar, your car picture, and a row of four buttons (back 10, play/pause, forward 10, sound). Includes build 173."];
    [self append:@"Version 0.23 / build 173: YouTube Autoplay on the car: when a video ends, ScreenLink tells YouTube it finished so YouTube sends the next video (Autoplay must be ON in YouTube). On the big map, drag the small video to any of the 4 corners. Same design as build 169 with more glass."];
    [self append:@"Version 0.23 / build 172: same design as build 169, with clear Liquid Glass on the bottom bar, cards and side panel."];
    [self append:@"Version 0.22.2 / build 169: Choose car now also has Paint color (Original, Black, White, Grey, Red, Blue, Green, Purple: the car body is repainted, stripes, windows and wheels stay) and Room light (Auto follows the paint, or Blue, Red, Purple, Orange, Green, White). Includes build 168."];
    [self append:@"Earlier build 168: premium Home fixes on the big screen: the Pause · YouTube · Music · Map · Start/Stop row and the Choose car button under the car now show, the car is bigger and higher, and Car screen says one short word (Connected, Waiting, Off). Includes build 167."];
    [self append:@"Earlier build 167: new premium Home. A dark studio with your car in the middle, its reflection on a glossy floor and a soft room light in the car's own color. Big screen (iPhone Duo opened or sideways): the list on the left (Now on the car, Video, Maps, Waiting screen, Phone sound, Keep playing, Small window, TikTok, Your car, Settings) and the car on the right with the video time, Car screen / ScreenLink / Quality and Pause · YouTube · Music · Map · Start/Stop. Small screen: the car on top, the same buttons and list below. Your car: choose one of the cars in the app or add your own picture from Photos (the iPhone cuts the car out). All functions are the same. Includes build 166."];
    [self append:@"Earlier build 166: iPhone Duo full screen works (build 165). Now, when the Duo is turned sideways, the pages keep clear of the clock and camera strip on the side, so the Maps and TikTok tiles and the 4K button are no longer covered. Includes build 165."];
    [self append:@"Earlier build 165: two versions. The normal file is for every iPhone. The Duo file is for the iPhone Duo: it uses iOS scenes and is marked as made for iOS 27.1, so the Duo can show it full screen without black bars (big screen = two columns). Includes build 164."];
    [self append:@"Earlier build 164: iPhone Duo test. Built with the newest Apple tools on the cloud Macs (Xcode 26) instead of Xcode 16, turns every way, and the Car Status words no longer break into pieces. Includes build 163 (two columns on the big screen)."];
    [self append:@"Earlier build 163: iPhone Duo. When the phone is opened (big inner screen) or turned sideways, Home shows the car status, time and Pause on the left and the tiles and Start / Stop on the right; the Video page shows the player on the left and quality, sound and volume on the right. Folding it back gives the normal one-column screen. All functions are the same. Includes build 162."];
    [self append:@"Earlier build 162: the waiting music on the car website now plays through the same sound system as the video (no music player element), so the car browser does not block it while driving. Includes build 161 (music from the car or the phone / Bluetooth)."];
    [self append:@"Earlier build 161: waiting music can come from the car website or from the phone (its speaker or Bluetooth to the car): Home > Waiting screen > Waiting music > Sound comes from. Either way it fades out smoothly when the video starts. Includes build 160 (song in the app)."];
    [self append:@"Earlier build 160: the waiting song is inside the app, ready to play: Crazy For You plays softly on the car while it waits for a video and fades out when the video starts. Turn it off or change it in Home > Waiting screen > Waiting music. Includes build 159 (waiting music) and 158."];
    [self append:@"Earlier build 159: waiting music. Home > Waiting screen > Waiting music: choose a song from Files. It plays softly on the car while it waits for a video, fades out smoothly when the video starts, and goes on from the same place next time. On/Off switch and volume (low by default). Includes build 158."];
    [self append:@"Earlier build 158: video stopping after about 30 seconds. 1) A late YouTube answer can no longer replace a newer one (YouTube's list grows while you watch; an old, shorter copy could make the car stop). 2) On Auto, when one picture piece arrives very slowly and the picture is about to run out, the video steps down to 720p at once instead of freezing. Includes build 157 and 156."];
    [self append:@"Earlier build 157: faster video switch when YouTube answers late. When you pick another video, YouTube sometimes answers the phone a few seconds after the phone stopped waiting (log: MEDIA PLAYLIST RESPONSE REJECTED, then 12 s waits and HTTP 504). Now every late answer for the same video is kept and used at once, so the car does not wait another 12 s. Includes build 156 (map saved on the phone)."];
    [self append:@"Earlier build 156: the map squares the phone loads are now also saved on the phone (up to 150 MB, only for as long as Google allows each one), so the map you already drove still shows on the car after the app restarts with no internet. While the internet works the phone also quietly loads the squares around the car, so a signal drop does not leave a blank map."];
    [self append:@"Earlier build 155: the car map keeps working when the internet is slow or gone. Before, every 4 minutes the map threw away all its pictures to refresh traffic, so a slow moment made the whole map blank. Now the phone keeps a permanent copy of every map square it has loaded and shows it whenever the internet cannot fetch a fresh one, so the map you already drove through stays on the car and your pointer keeps moving from GPS (no internet needed). Brand-new areas you have never loaded still need internet once."];
    [self append:@"Earlier build 154: no more turning the app off and on. When the Hotspot is on but the car cannot reach the phone for about 90 seconds (the Wi-Fi dropped and came back, and the car shows connecting to phone), ScreenLink does by itself what restarting the app used to do: it reconnects the VPN and rebuilds the listeners (log: CAR DEEP RECONNECT), so the car comes back on its own. This cannot fix weak Wi-Fi, only recover faster when it returns."];
    [self append:@"Earlier build 153: the car map now looks like the phone map. When ScreenLink is open in front, the car shows the phone's own Google map picture (same look as the phone), instead of the flat tiles. When the app is in the background, iOS does not let the real map draw, so the flat Google tiles are used as before. On weak internet the car keeps the map it already has and your pointer keeps moving from GPS (no internet needed)."];
    [self append:@"Earlier build 152: two things. 1) When the car asks to connect, Allow / Not now now pops up on Home — no need to open Developer. 2) When the video is lost or stuck (often on weak car Wi-Fi), the map keeps working: after 8 s with no new picture the map gets first place on the car link, so the pointer and your location stay live and on time instead of waiting behind a dead video. The phone map/navigation keeps running as before."];
    [self append:@"Earlier build 151: fixes the stuck video switch. When you pick another video, the car sometimes got HTTP 404 (the phone had just dropped the old video and the new pieces were not ready for a moment) and then waited 2 to 10 seconds. Now it retries fast (about 1 second) a few times at the start of a new video, so it recovers by itself instead of showing waiting until you pick another video."];
    [self append:@"Earlier build 150: trip timer. Each trip, ScreenLink times the first start: app open, car joined the Hotspot, car page, YouTube AirPlay, video handed over, first picture (TRIP TIMING line). The whole log is also saved in phone storage, so closing the app does not lose it. Developer → Copy trip log (last 3 trips)."];
    [self append:@"Earlier build 149: read-ahead store: while the internet is good, the phone downloads up to 3 minutes of the playing video ahead into phone storage (deleted when the video changes), so a minute without internet does not stop the car. The car says why it waits (phone internet slow, or video ready on the phone and the car Wi-Fi slow). When the internet is too slow for 4K / 1440p, the phone asks once whether to use Auto."];
    [self append:@"Earlier build 148: glass Home chosen by the user: the car photo fills the screen, black status card with Open YouTube, big car video time, glass bar with Pause, glass tiles (Phone sound, Keep playing, Maps, Small window, Waiting screen, TikTok) with ON/OFF badges, Start/Stop ScreenLink, bottom bar Home · Video · Map · Menu. Video page: big Pause, ±10 s, timeline, quality, sound, volume. All functions unchanged."];
    [self append:@"Earlier build 146: fast first start when you get into the car. When the car page comes back, the phone wakes everything by itself (CAR ARRIVED) and warms its mobile internet and YouTube connections (WARM-UP); Home shows Car ready. YouTube connections stay open between pieces. The car page reconnects every second when it wakes and warms its own connections and video decoder. Tip: when you get in, open iPhone Settings → Personal Hotspot until the car joins."];
    [self append:@"Earlier build 145: phone sound of other apps (Messenger, Telegram). Apple Lossless sound is now unpacked by Apple's own open-source decoder instead of the iPhone unpacker that refused every packet, and sound locked with the newer AirPlay 2 key (shk) is opened too. Turn Phone sound On. The log line AIRPLAY SOUND now also says which lock the iPhone used."];
    [self append:@"Earlier build 144: the phone buzzes and shows a message when YouTube sends only sound (pick ScreenLink from the TV icon inside YouTube) or when the car leaves the Wi-Fi."];
    [self append:@"Earlier build 143: video first on the Wi-Fi. The car loads the far map squares only when there is no video or 8 s of picture is ready, so the map does not take the Wi-Fi the video needs. Car requests that arrive without the right address get an immediate try-again answer instead of waiting, and the log shows what they were. Includes build 142."];
    [self append:@"Earlier build 142: no more closing the app when the car gets stuck. If YouTube handed a video over but the car page says nothing for 20 s, ScreenLink reconnects the car by itself (log: CAR STUCK / CAR RECONNECT); Home then says Car is not answering, and the blue Start button does the same at once. If the car page got the video but shows no picture for 20 s, it reloads itself once. Includes build 141."];
    [self append:@"Earlier build 141: car map like the phone map. The car uses the same map type as the phone (satellite with names, or road map) with traffic, names and icons twice as big, a thicker blue route and a bigger blue arrow with a white glow; each map square is 4 times lighter, so the car map loads faster. Includes build 140."];
    [self append:@"Earlier build 140: auto zoom on the car map like Google Maps. It zooms in smoothly as a turn comes closer (from 300 m), zooms out a little when you drive fast, and changes gently; the + and - buttons still move it from there. Includes build 139."];
    [self append:@"Earlier build 139: car map like Google Maps on CarPlay. While navigating, the car map is the dark road map (clear roads) with the route in blue and its slow parts in orange and jams in red; a lower 3D angle, more far squares and a softer horizon. On the phone, big clear buttons above Google\'s arrival bar: ScreenLink (back to Home, navigation keeps running) and End. Includes build 138."];
    [self append:@"Earlier build 138: car map far away. In the tilted 3D car map the far part of the road was empty. A second layer of larger map squares now fills the far part (it loads after the near squares, so the near map stays fast), and the horizon fades softly like Google Maps. Includes build 137."];
    [self append:@"Earlier build 137: car map like Google Maps. Live traffic (green, orange, red roads) on the car map, refreshed every 4 minutes without a blank map; the car moves smoothly between updates (it glides over the real time between positions) and updates twice a second also while the video plays; drag the small car map to any of the 4 corners and it stays there. The car arrow is drawn where the car is now (from its speed and the age of the GPS point), not where it was at the last update. Includes build 136."];
    [self append:@"Earlier build 136: routes and traffic like Google Maps. Before Start the map shows up to 3 routes with their times (\"fastest\", \"+6 min traffic\"), traffic in orange and red on the chosen route, and Google\'s navigation drives exactly the route you chose. While driving: today\'s traffic delay or gain, and every 3 minutes a check for a faster route (\"Faster route · saves 4 min · Take\"). The car map tilts into a 3D view while driving. Includes build 135."];
    [self append:@"Earlier build 135: Maps switch and background navigation. The Maps line on Home has a real On/Off switch (On: maps work on the phone and the car; Off: video only). Tapping the line shows the map at once. Google\'s navigation keeps running when you leave the app or lock the phone (background location and Google\'s turn notifications). Includes build 134."];
    [self append:@"Earlier build 134: Google\'s own navigation. When you start a route, the phone map becomes Google\'s own navigation screen (Google\'s turn banner, lanes, speed, voice, re-centre and arrival bar, as in the Google Maps app); ScreenLink only adds its round buttons (back, search, voice, car map, end). The car and the cube get Google\'s turns as before. When Maps opens, a line at the top shows Google\'s own answer about your key (log: MAP KEY CHECK). Includes build 133."];
    [self append:@"Earlier build 133: map test. This build leaves out Google\'s navigation kit (added in build 128) to find out whether it is what makes the map picture grey. Turns come from ScreenLink\'s own logic again. The map buttons at the top no longer wrap into big circles. Phone sound: the key is now chosen by checking that the unlocked pieces look like real sound (log: with the plain/mixed key, N% of pieces look like real sound), and if they look right but still do not unpack, two other forms of the settings block are tried. Includes build 132."];
    [self append:@"Earlier build 132: Phone sound, unlock fix. The build 131 test log showed the other apps\' sound arrives (Apple Lossless) but every packet was rejected as bad data, which means it was unlocked with the wrong key. ScreenLink now keeps both possible keys and switches by itself when the sound cannot be unpacked. Log: AIRPLAY SOUND: unlocked and unpacked ✓. Includes build 131."];
    [self append:@"Earlier build 131: driving screen in the style of Google Maps. Green turn banner across the top with the lanes inside it and Then under it, small white round buttons on the right (back to ScreenLink, compass, search, voice, map on the car), Re-centre on the left, and a bottom sheet with the time in green, distance and arrival, a round X to end and a route button. While driving there is no top bar, so nothing covers the banner. ScreenLink\'s own silent keep-awake sound now plays only when Small window (PiP) is Off, and never restarts while another app (Messenger, Telegram) is playing sound. Includes build 130."];
    [self append:@"Earlier build 130: map proof and layout. The map screen\'s back button and car-map switch now sit in their own bar above the map, so they no longer cover the turn banner. The log now shows MAP PICTURE LOADED or MAP PICTURE NOT LOADED, MAP SQUARES FOR THE CAR with Google\'s answer, and GOOGLE SAYS lines copied from Google\'s map kit (its own reason when it refuses the map). Includes build 129."];
    [self append:@"Earlier build 129: Phone sound fix. The sound of other apps arrives as AAC-ELD, which needs a small settings block to be unpacked; build 128 had none, so nothing played. Also the keep-awake sound no longer switches the sound mode back while a voice plays. The first AIRPLAY SOUND line is written as soon as sound arrives. Includes build 128."];
    [self append:@"Earlier build 128: Phone sound, new way. ScreenLink is the old kind of AirPlay device, so iOS sends the sound of every app to it and those apps were silent. With Home > Phone sound On, ScreenLink unpacks that sound and plays it on the phone speaker; the car video is not touched. Off by default. Log: AIRPLAY SOUND … every 20 s while sound arrives. The build 124 way (picture-only device) is removed because it hid ScreenLink from AirPlay. Includes build 127."];
    [self append:@"Earlier build 127: Google navigation engine. While driving a route, the turns, the lanes, the distances, the arrival time and new routes now come from Google\'s Navigation SDK (the engine of the Google Maps app), not from ScreenLink\'s own turn logic. Lanes show under the turn banner on the phone. The car and the cube get Google\'s turn through the same path as before. If Google cannot start (Navigation SDK not enabled for the key, terms refused), the old logic runs and the log says why: GOOGLE NAVIGATION: …. Includes build 126."];
    [self append:@"Earlier build 126: background without PiP. The silent keep-awake sound starts when you press Start (not only after iOS paused the app) and is restarted if something stops it. New line on Home: Small window (PiP) On / Off; with Off no small window opens. Log: BACKGROUND (when you leave) and BACKGROUND REPORT (when you come back: how long away, and whether iOS paused ScreenLink). Includes build 125."];
    [self append:@"Earlier build 125: Maps switch. Home > Maps asks to open the maps. Closed (default): no map system runs and the car asks for no map, only the video. Open: the phone map, the map beside the video in the car and the Orbit Cube turns work again; the car gives the video first place. Tap Maps again to show the map or to close all maps. Includes build 124."];
    [self append:@"Earlier build 124: Phone sound. New line on Home (on by default): in YouTube mode ScreenLink is announced as a picture-only AirPlay device, so the sound of other apps (Messenger, Telegram …) stays on the phone speaker while the car plays the video. If ScreenLink VPN Phone is missing in YouTube with it on, switch it off, then Disconnect all and Start. Includes build 123."];
    [self append:@"Earlier build 123: TikTok auto scroll, more ways and proof. After each try ScreenLink checks whether the page really moved; if not it tries the next way: scroll to the next video, the page\'s next button, the arrow key, then a finger swipe made by the app. The log says which way worked (TIKTOK: auto scroll result) and what the page is made of (TIKTOK PAGE lines: number of videos, how the list scrolls, control names, boxes on top, what ScreenLink hid). Includes build 122."];
    [self append:@"Earlier build 122: TikTok auto scroll and next video ready. Auto scroll now follows the car: when the car reaches the end of the video, ScreenLink moves the page to the next one (and tries three ways to move it). The playing TikTok video and the next ones on the page are downloaded whole to the phone, so the car gets them from memory. Log: TIKTOK: the car reached the end …, TIKTOK: preparing the next …, MEDIA FILE READY. Includes build 121."];
    [self append:@"Earlier build 121: lighter 4K. A picture larger than 1440p is painted at the size of the car screen instead of at full 4K size, about four times less painting work; 1440p and smaller are unchanged. The CAR PLAYER summary line now shows the real video size and the painted size, paint time, screen step time, and LIKELY CAR TOO SLOW or LIKELY INTERNET TOO SLOW. Includes build 120."];
    [self append:@"Earlier build 120: TikTok stays inside ScreenLink. Every page move in the TikTok screen is now opened in place and is not offered to the TikTok app or Safari, also when the page itself jumps after a tap. Log: TIKTOK: page moved to … kept inside ScreenLink. Includes build 119."];
    [self append:@"Earlier build 119: Keep playing. New line on Home (on by default): a pause or stop that YouTube sends when another app takes the sound, for example a Telegram voice message, is ignored and the car plays this video to its end. Pause with the ScreenLink pause button. Log: KEEP PLAYING …, and AIRPLAY SOUND ARRIVING when the iPhone sends sound to ScreenLink instead of the phone speaker. Includes build 118."];
    [self append:@"Earlier build 118: unstick video downloads. A download from the video site that gets no data for 5 seconds is dropped and tried again on a new connection (up to 3 tries) instead of blocking the car for 21 seconds. New log lines: MEDIA PIECE SLOW / RECOVERED / FAILED (internet to phone), MEDIA PIECE TO CAR SLOW / NOT DELIVERED (phone to car), MEDIA PIECE REFUSED (all download places busy). Includes build 117."];
    [self append:@"Earlier build 117: cinematic entrance. When the app opens, the car pictures fill the screen; scrolling moves the camera (back, side, three-quarter view), then the status appears and the picture flies into its place on Home. A tap plays the rest alone. It needs the four entrance pictures inside the app; without them the old short entrance plays. Nothing in the video path changed. Includes build 116."];
    [self append:@"Earlier build 116: new Home screen. Dark and simple: the status under the name, one big picture (your waiting screen picture when you have one), round quick buttons (Start, pause, video settings, waiting screen, Disconnect all) and a list: Video, TikTok, Waiting screen, Maps, Orbit Cube, Help. The menu button at the top right opens the Developer screen and the test log. Every function works as before. Includes build 115."];
    [self append:@"Earlier build 115: My waiting screen. Home, Maps button, Waiting screen: choose pictures, GIFs or short videos from Photos. The car shows them while it waits and while a video loads, and changes to the YouTube picture with the transition you pick (Fade, Zoom, Slide, Flash, Dark dip). Files stay on the phone and go only to your car. Includes build 114."];
    [self append:@"Earlier build 114: faster video start. The phone now fetches the two YouTube lists the car needs first (not all 20 in turn) and downloads the first video and sound pieces at once, before the car asks (log: MEDIA WARM-UP). The car notices a new video within 0.4 s instead of 1 s. On Auto, after a slowly downloaded video the next one starts at 720p. The player itself is unchanged. Includes build 113."];
    [self append:@"Earlier build 113 TEST: TikTok page no longer keeps asking to open the app (it presses Not now and hides Open app buttons), and has an Auto button: when it is ON the next video starts by itself when the current one ends. Everything else is build 112."];
    [self append:@"Earlier build 112 TEST: TikTok stays inside ScreenLink. Taps no longer jump to the TikTok app or the App Store, and sign-in windows (for example Continue with Google) open inside ScreenLink. If Google refuses to sign in inside an app, use email or username with a password. Everything else is build 111."];
    [self append:@"Earlier build 111 TEST: TikTok inside ScreenLink without screen recording. Tap the Maps button on Home, then Open TikTok (test). Log in, play a video, tap Send to car or the AirPlay button and choose ScreenLink VPN Phone. Every step writes a TIKTOK TEST line here. It may not work; that is what this build finds out. Everything else is build 110."];
    [self append:@"Earlier build 110: finds and fights iOS pausing ScreenLink in the background. A one-second heartbeat notices when iOS paused or slowed the app (log: APP PAUSED BY iOS / BACKGROUND WORK SLOWED) and then starts a silent sound so iOS keeps the app running at full speed without PiP. The loop that accepts the car connections runs at normal priority. The two build 109 changes that forced new connections (4 s give-up, page reload) are removed. Maps stay closed."];
    [self append:@"Earlier build 109: video stability. With Quality on Auto, when picture pieces arrive too slowly the video steps down by itself (1080p to 720p to 480p) instead of freezing; a quality you choose yourself is never changed. A stuck request is retried after 4 s (was 7 s). The car page loads itself again after 45 s without any answer. Maps stay closed as in build 108."];
    [self append:@"Earlier build 108: ALL MAP SYSTEMS CLOSED. No map screen on the phone, no map on the car, and the car page asks the phone for no map data. Only the video runs. Everything else is as in build 107."];
    [self append:@"Earlier build 107: video first. The car map can no longer take the connections the video needs: one map download at a time while a video plays, none while a video is starting or short of picture, and the phone gives up on a slow map square after 2 s. The CAR PLAYER summary now also says whether a map is running and how fast the last picture piece downloaded. Player and quality choices unchanged."];
    [self append:@"Earlier build 106: stability. (A) Status light on Home: green Car connected, yellow or red with the one thing to do (hotspot, 3.3.3.3 link, phone internet, phone hot, car not opened). (B) Self-repair every 5 s also in the background: dead listeners are rebound and the 3.3.3.3 link is reconnected. (D) When the phone internet returns, the car retries the video at once. 4K and 1440p choices unchanged. Player unchanged."];
    [self append:@"Earlier build 105: (1) ScreenLink stays awake in the background while sharing, without PiP (location keep-alive, blue mark). (2) New fast car map: the car draws it itself from map squares this iPhone hands over, so drag and zoom are instant and the car never contacts Google. Needs Map Tiles API on your Google key; the map screen shows an orange button if it is missing. Video unchanged."];
    [self append:@"Earlier build 104: for China-version cars the car browser now talks only to this iPhone and never to Google. The car map comes from the phone as pictures; search, place card, Start, zoom, drag and tap-a-place work through the phone. If the map picture for a locked phone fails, an orange Tap to fix button says why (Maps Static API). The Google-drawn car map is a switch in Maps Settings, off by default. Cube status now lists what the cube offers."];
    [self append:@"Earlier build 103: new switch in the map settings, Orbit Cube (Bluetooth): sends the next turn, distance, road name and minutes left of the ScreenLink Maps route to an Orbit Cube display. Off by default. Nothing else changed. Includes build 102."];
    [self append:@"Earlier build 102: the log now says how long each video took to show its first picture (CAR PLAYER: start took ...), to find why the first video is slow. Measuring only; playback is unchanged. Includes build 101."];
    [self append:@"Earlier build 101: the map screen now says if the car draws the map itself (works when you leave the app) or not. If Google refuses the key on the car website, an orange Tap to fix button shows the steps and a box to paste a website key; the car then reloads its map. Includes build 100."];
    [self append:@"Earlier build 100: the big car map is touched directly like the phone (drag, pinch, turn, tilt, Re-centre). Search on the car with saved places and Google suggestions. Tap a place name on the map to open that place with its real name, pick a route and press Start on the car. Traffic and route refresh every 2 minutes while driving. Includes build 99 (Google look). Video unchanged from build 97."];
    [self append:@"Earlier build 99: the car map now looks like Google Maps navigation: 3D view that turns with the car, real Google day and night colours, live traffic, blue route with a red destination pin, smooth movement, Google-style turn banner with arrows and an arrival card. Only the map changed; video unchanged from build 97."];
    [self append:@"Earlier build 98: the car draws the navigation map itself from the phone GPS and route, so it keeps working when you leave ScreenLink or lock the phone. Car map ON/OFF switch on the map screen. Needs Maps JavaScript API on your Google key. Video unchanged from build 97."];
    [self append:@"Earlier build 97: the car keeps a saved copy of the website. If the car reloads while it cannot find car.tesla4khmer.com, it shows the ScreenLink page and reconnects by itself instead of server IP address could not be found. Open the website once with the phone connected so the copy is saved."];
    [self append:@"Earlier build 96: while the car is lost, the log says WEBSITE STILL LOST every 30 s with Personal Hotspot and 3.3.3.3 status. Includes build 95 (late YouTube answers kept, car page never gives up)."];
    [self append:@"Earlier build 95: when YouTube answers a playlist request late (it was rejected and the car waited ~55 s), the late answer is now kept; the car page never stops recovering by itself (no more Press Retry video). Use Auto quality: 4K is too heavy for the hotspot."];
    [self append:@"Earlier build 94: car player keeps retrying for about 30 s when the car loses the phone for a moment (Failed to fetch), instead of giving up after about 6 s while video was still buffered. Includes 3.3.3.3, connection fixes and 1440p/4K test."];
    [self append:@"Earlier build 93: optional 1440p and 4K TEST quality on the Home player switch (car page follows it). Auto, 720p and 1080p are unchanged. 4K needs more Wi-Fi and car decoding power; if it freezes, go back to Auto."];
    [self append:@"Earlier build 92: VPN address changed from 240.3.3.3 to 3.3.3.3 (a normal address that DNS servers do not drop). Car website: https://car.tesla4khmer.com/video (its internet DNS record must also point to 3.3.3.3); HTTP fallback: http://3.3.3.3:8080."];
    [self append:@"Earlier build 91: Opening Navigation map no longer drops YouTube AirPlay/PiP: map voice directions and voice search share ScreenLink\'s audio session (playback, mix with others) instead of switching it to voice-prompt/record. Previous changes: Version 0.20.53 / build 90: Detects when YouTube sends sound only (AirPlay audio, no video) so the car gets no new video and PiP keeps the old one; Home, the log and a notification say to choose ScreenLink VPN Phone in YouTube AirPlay again. Previous changes: Version 0.20.52 / build 89: Notifications tell you what to do to keep the car stream playing while ScreenLink is in the background: PiP closed or not running, ScreenLink about to be paused, car screen connection lost, VPN off, website certificate, Local Network permission, car video stopped, plus a one-time PiP tip. Tap a notification to open ScreenLink and resume. Previous changes: Version 0.20.51 / build 88: The rear-screen map stays on when the Navigation map screen is closed, ScreenLink Home is open, another app is open or the phone is locked: it uses the GPS-moved Google map picture with a car marker and the next turn. No screen recording fallback. Previous changes: Version 0.20.50 / build 87: ScreenLink Maps: Car Maps navigation (Google Maps, voice, search, re-routing) inside ScreenLink through Home → Navigation map, using the one 3.3.3.3 VPN and website. The car screen shows a small map with the next turn and arrival beside the video; tap to swap. Video playback unchanged. Previous changes: Version 0.20.49 / build 86: Cosmic Glass Home: animated space background with stars and aurora, a 3D car stage that tilts with the phone and your finger, glass status card with a glowing border while sharing, a shimmering Start button with haptics and a staggered entrance. Respects Reduce Motion. Developer and video playback unchanged. Previous changes: Version 0.20.48 / build 85: ScreenLink Mission Dynamic Island: original rocket, UFO, roadster and comet characters (new one each video), self-running T-minus countdown while waiting for YouTube, Liftoff when the car starts playing, a ring that fills with the video and time left, Hovering when paused, Signal lost and Landed. Video playback unchanged from build 83. Previous changes: Version 0.20.47 / build 84: Live Car Player widget (small, medium, large) shows On/Off, car connection, playing time, quality and volume with play/pause, 10 s skips, volume, mute, quality, sound and Start/Stop. Control Center (iOS 18): ScreenLink On/Off toggle, Car Play/Pause and Car Mute. Video playback unchanged from build 83. Previous changes: Version 0.20.46 / build 83: Website connections stay open up to 2 minutes idle and the car retries a failed check once at once, removing the repeating Failed to fetch. Keep the iPhone unlocked: iOS stops PiP and suspends ScreenLink when the phone locks. Previous changes: Version 0.20.45 / build 82: 32 phone connection slots in the app (was 12) and kept-open website connections close after 5 s idle, so PiP and the car are not refused (WEBSITE BUSY). Previous changes: Version 0.20.44 / build 81: Long YouTube videos no longer fill the media playlist registry (16384 references in the app, was 4096), which made PiP fail and let iOS suspend ScreenLink. Previous changes: Version 0.20.43 / build 80: The HTTPS car website keeps its connections open (keep-alive, 10 s idle) instead of a new connection, name lookup and secure handshake for every request. HTTP 3.3.3.3 unchanged. Previous changes: Version 0.20.42 / build 79: The car player keeps two video downloads in flight, so a new video builds its buffer quickly instead of freezing in the first 10-15 s. Previous changes: Version 0.20.41 / build 78: Auto and 1080p quality are capped at 1920x1088 pixels (720p at 1280x720), so ultra-wide 2560x1072 videos use 1920x804 and the 20 s read-ahead can fill. Previous changes: Version 0.20.40 / build 77: The ScreenLink VPN answers name lookups for car.tesla4khmer.com with 3.3.3.3 itself, so the car website does not depend on an internet DNS answer (server IP address could not be found). Route probe status shows localDNSAnswers. Previous changes: Version 0.20.39 / build 76: The WebCodecs car player now downloads video up to 20 s and sound up to 12 s ahead (was about 2 s video), so short phone or network pauses no longer freeze the picture while sound continues. Decoding and canvas timing unchanged. Previous changes: Version 0.20.38 / build 75: The car page sends its playback problems to this log as CAR PLAYER lines (decoder restarts, picture holds, software decoder switch, player and connection errors, and a summary each minute). Copy test log is all that is needed. Previous changes: Version 0.20.37 / build 74: WebCodecs canvas player: if the hardware video decoder stalls twice within a minute (picture stops, sound continues), the session switches to the software decoder instead of freezing again. Optional ?decoder=software or ?decoder=hardware. Previous changes: Version 0.20.36 / build 73: The car website uses the WebCodecs canvas player by default again, as in build 69. The build 71 browser video player is optional with ?engine=browser. Keeps website certificate import and website diagnostics. Previous changes: Version 0.20.35 / build 72: Developer → Import website certificate: pick your earlier ScreenLink IPA (or certificate + key files) once; the certificate is checked, kept in ScreenLink and used by future builds, so new IPAs no longer need it added. Includes build 71 browser video player on the car website. Previous changes: Version 0.20.34 / build 71: The car website now plays YouTube with the browser's own video player (HLS.js), the same path as the http://3.3.3.3:8080 fallback that played without freezing, drawn on the canvas with Web Audio volume and Normal/Music. The WebCodecs player is unchanged and available with ?engine=webcodecs. Phone and widget controls, approval, reconnect, PiP, VPN and build 70 website diagnostics retained. Previous changes: Version 0.20.33 / build 70: Website diagnostics only. The phone log now records HTTPS handshake failures with the reason, connections refused because all 12 slots are busy, wrong-address requests, and WEBSITE SILENT / WEBSITE BACK when the car stops or resumes HTTPS requests. The car page status shows the exact browser error and time. Player, audio, AirPlay media delivery, PiP, VPN and widgets unchanged. Previous changes: Version 0.20.32 / build 69: Interactive Home Screen Car Player widget for quality, volume, mute, play/pause, seek and sound preset during an active session. Previous changes: Minimal fullscreen YouTube car page; quality, volume, sound preset, pause and seeking controlled on the phone. Video selection remains in YouTube. Decoder, canvas timing, audio scheduler and AirPlay media delivery unchanged. Policy-denied discovery retries on foreground or Start; no repeated denied-permission loop. No recording. Original website disconnect cause remains unconfirmed. Previous changes: Removes saved/offline website; retires old browser cache. Connection interruptions retain buffered media while reauthorizing; same-browser proof survives reload/hotspot peer changes. No HTTPS watchdog. Build64 playback, audio, PiP, VPN and widgets retained. Physical Tesla reconnection still requires validation. Previous changes: Light/dark glass home and website; user car decoration stops before sharing; expanded widget and Dynamic Island app-opening controls. Build 63 playback, audio, AirPlay and PiP recovery preserved. Previous changes: Repair dead AirPlay and web listeners in place on foreground; restore the selected real-media PiP mode after returning without recording or clearing viewer authorization. Retain newest late decoded frame and preserve decoder references during timestamp catch-up. Retains build 60: New client home and coordinated icon/cover; full technical controls remain in Developer. Disconnect All stops sharing, background tasks and only ScreenLink VPN, with confirmation and cancelled pending starts. Home Screen controls use explicit app-opening Start/Disconnect deep links. All extension identifiers are preserved. Retains build 59: Recovers defunct Bonjour handles on foreground without restarting healthy AirPlay listeners or viewer authorization. Real-media PiP stall recovery is bounded and never reopens dismissed PiP. Video-only catch-up preserves the audio decoder and clock under delayed video decoding. Bounded playlist snapshots replace permanent registry exhaustion. Physical-device background endurance still requires testing. Retains build 57: The explicit Start YouTube + PiP button starts the receiver without recording and remembers a PiP request before AirPlay arrives. Open YouTube, select ScreenLink, and return once to ScreenLink to let real media prepare the movable PiP. No dummy video is generated. Retains the PiP controller across gaps between songs, pauses while the source is absent, and replaces actual media on a new epoch. Coexistence with YouTube AirPlay still needs physical-device verification. No fixed background duration is promised. Retains build 56: Connection request deadlines now cover response bodies as well as headers, preventing interrupted JSON responses from hanging automatic discovery and health polling. Cached-page restoration now restarts discovery; late approval replies cannot revive abandoned pages. Repeated YouTube Start preserves an already-running receiver. Background button no longer implies a reserved 30-minute grant. Auto source quality accepts lower resolutions up to 1080p. Viewer re-authenticates after sustained connection loss without interrupting healthy buffered playback, resets stale Maps state on a new connection, and supports authenticated hotspot peer changes. Adds elapsed-time background expiration diagnostics. YouTube-only starts the app-owned AirPlay receiver without ReplayKit recording. Removes the recording-based YouTube shortcut from build 52. Copy YouTube website link never opens recording. PiP stays optional and manual. The existing timed task is controlled by iOS and may end early; returning to ScreenLink resumes its receiver. No unlimited background runtime is promised. Maps screen broadcast remains a separate, explicitly labelled choice. Retains inline Tesla buttons, HD range downloads and in-place transport retries. Audio and Maps engines are unchanged."];
    self.broadcastTimer=[NSTimer scheduledTimerWithTimeInterval:2 target:self selector:@selector(probeBroadcast) userInfo:nil repeats:YES];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(background) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(active) name:UIApplicationDidBecomeActiveNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(foreground) name:UIApplicationWillEnterForegroundNotification object:nil];
    [self buildHome];[self widgetDiagnostics];if(self.userDisconnected)[self disconnectAll];
}
- (void)ensurePolling {
 if(!self.broadcastTimer)self.broadcastTimer=[NSTimer scheduledTimerWithTimeInterval:2 target:self selector:@selector(probeBroadcast) userInfo:nil repeats:YES];
}
- (BOOL)permitExplicitStart {
 if(self.disconnectFlow.running||self.vpn.disconnecting){[self append:@"Disconnect is still in progress. Wait for confirmation before starting."];return NO;}
 self.userDisconnected=NO;self.disconnectNeedsAttention=NO;self.homeFailure=nil;[NSUserDefaults.standardUserDefaults setBool:NO forKey:@"manualDisconnected"];[self ensurePolling];return YES;
}
- (void)buildHome {
 self.previewIndex=[self.developerStack.arrangedSubviews indexOfObject:self.previewSlot];
 UIButton *back=[UIButton buttonWithType:UIButtonTypeSystem];[back setTitle:@"‹ Home" forState:UIControlStateNormal];back.accessibilityIdentifier=@"developer.home";[back.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[back addTarget:self action:@selector(showHome) forControlEvents:UIControlEventTouchUpInside];[self.developerStack insertArrangedSubview:back atIndex:0];self.previewIndex++;
 self.dashboard=[ScreenLinkHomeView new];self.dashboard.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.dashboard];
 /* Build 148: the glass Home fills the whole screen (car photo behind the clock and the home bar). */[NSLayoutConstraint activateConstraints:@[[self.dashboard.topAnchor constraintEqualToAnchor:self.view.topAnchor],[self.dashboard.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[self.dashboard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[self.dashboard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]]];
 __weak Controller *weak=self;
 self.dashboard.playerAction=^(NSDictionary *request){[weak phonePlayerControl:request];};
 self.dashboard.startAction=^{[weak startHome];};self.dashboard.mapAction=^{[weak showMaps];};[NSUserDefaults.standardUserDefaults registerDefaults:@{@"keepPlaying":@YES,@"phoneSound":@NO,@"autoOpenYouTube":@YES,@"autoNextVideo":@YES,@"autoStartOnOpen":@NO}];/* Build 127: Phone sound made ScreenLink vanish from the AirPlay list on the user's iPhone (build 126), so it is off for everyone, also for phones that still have it on from 124-126. */if(![NSUserDefaults.standardUserDefaults boolForKey:@"phoneSoundReset127"]){[NSUserDefaults.standardUserDefaults setBool:YES forKey:@"phoneSoundReset127"];[NSUserDefaults.standardUserDefaults setBool:NO forKey:@"phoneSound"];}[NSUserDefaults.standardUserDefaults synchronize];self.dashboard.moreAction=^(NSString *key){[weak openMore:key];};{Class engine=NSClassFromString(@"SLGoogleNav");if(engine)[(id<SLKeepAwakeAPI>)engine setLog:^(NSString *line){dispatch_async(dispatch_get_main_queue(),^{[weak append:line];});}];}{Class sound=NSClassFromString(@"SLAirPlaySound");if(sound)[(id<SLKeepAwakeAPI>)sound setLog:^(NSString *line){dispatch_async(dispatch_get_main_queue(),^{[weak append:line];});}];}self.dashboard.disconnectAction=^{[weak disconnectAll];};self.dashboard.developerAction=^{[weak showDeveloper];};self.dashboard.copyAction=^{[weak youtubeOnlyWebsite];};
 [self showHome];
}
- (void)phonePlayerControl:(NSDictionary *)command {
 if(self.userDisconnected||self.disconnectFlow.running){[self append:@"Start ScreenLink before using the car player controls."];return;}
 if(self.receiver.isRunning&&self.receiver.mediaOnly){
  if([self.receiver applyPhoneViewerControl:command])[self.dashboard showPlayerState:[self.receiver nativeMediaState]];
  else [self append:@"Car player control unavailable. Connect YouTube AirPlay and choose a video first."];
  return;
 }
 if(!self.broadcastArmed){[self append:@"Start ScreenLink before using the car player controls."];return;}
 NSUInteger generation=self.mediaStartGeneration;
 NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"http://127.0.0.1:8080/local/viewer/playback"]];request.HTTPMethod=@"POST";request.timeoutInterval=2;
 [request setValue:@"app" forHTTPHeaderField:@"X-ScreenLink-Control"];[request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];request.HTTPBody=[NSJSONSerialization dataWithJSONObject:command options:0 error:nil];
 [[NSURLSession.sharedSession dataTaskWithRequest:request completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){dispatch_async(dispatch_get_main_queue(),^{
  if(generation!=self.mediaStartGeneration||self.userDisconnected)return;
  if(error||[(NSHTTPURLResponse *)response statusCode]!=200){[self append:@"Car player control was not confirmed. Check the receiver and choose a YouTube video."];return;}
  id state=data.length?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
  if([state isKindOfClass:NSDictionary.class])[self.dashboard showPlayerState:state];
 });}] resume];
}
- (void)showHome {
 [self loadViewIfNeeded];if(!self.dashboard.hidden&&self.previewSlot.superview==self.dashboard.previewHost){[self updateHome];return;}self.developerScroll.hidden=YES;self.dashboard.hidden=NO;
 [NSLayoutConstraint deactivateConstraints:self.previewConstraints?:@[]];[self.developerStack removeArrangedSubview:self.previewSlot];[self.previewSlot removeFromSuperview];
 self.previewSlot.translatesAutoresizingMaskIntoConstraints=NO;[self.dashboard.previewHost addSubview:self.previewSlot];
 self.previewConstraints=@[[self.previewSlot.topAnchor constraintEqualToAnchor:self.dashboard.previewHost.topAnchor],[self.previewSlot.bottomAnchor constraintEqualToAnchor:self.dashboard.previewHost.bottomAnchor],[self.previewSlot.leadingAnchor constraintEqualToAnchor:self.dashboard.previewHost.leadingAnchor],[self.previewSlot.trailingAnchor constraintEqualToAnchor:self.dashboard.previewHost.trailingAnchor]];[NSLayoutConstraint activateConstraints:self.previewConstraints];[self updateHome];
}
// Build 178: Auto options, each can be turned on or off.
- (void)showAutoOptions {
 NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
 NSArray *items=@[@[@"autoOpenYouTube",@"Open YouTube after Start"],@[@"autoNextVideo",@"Play the next YouTube video"],@[@"autoStartOnOpen",@"Start when ScreenLink opens"]];
 UIAlertController *sheet=[UIAlertController alertControllerWithTitle:@"Auto" message:@"Tap one to turn it on or off." preferredStyle:UIAlertControllerStyleActionSheet];
 __weak typeof(self) weakSelf=self;
 for(NSArray *item in items){NSString *key=item[0];BOOL on=[d boolForKey:key];
  [sheet addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@  %@",on?@"✅":@"⬜️",item[1]] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){
   [d setBool:!on forKey:key];[weakSelf append:[NSString stringWithFormat:@"AUTO: %@ is now %@.",item[1],!on?@"ON":@"OFF"]];[weakSelf refreshHomeExtras];[weakSelf showAutoOptions];}]];}
 [sheet addAction:[UIAlertAction actionWithTitle:@"🚗 Start in the car by itself (set up)…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){
  UIAlertController *help=[UIAlertController alertControllerWithTitle:@"Start in the car by itself" message:@"Set it once (30 seconds):\n\n1. Tap Open Shortcuts below.\n2. Tap Automation (bottom), then + (top right).\n3. Choose Bluetooth and pick your car (or Wi-Fi and pick the car's Wi-Fi).\n4. Choose Run Immediately, then Next.\n5. Search ScreenLink and tap Start ScreenLink. Done.\n\nNow when the phone connects to the car, ScreenLink starts by itself. Turn on \"Open YouTube after Start\" to go straight to YouTube." preferredStyle:UIAlertControllerStyleAlert];
  [help addAction:[UIAlertAction actionWithTitle:@"Open Shortcuts" style:UIAlertActionStyleDefault handler:^(UIAlertAction *b){[UIApplication.sharedApplication openURL:[NSURL URLWithString:@"shortcuts://"] options:@{} completionHandler:nil];}]];
  [help addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[weakSelf presentViewController:help animated:YES completion:nil];}]];
 [sheet addAction:[UIAlertAction actionWithTitle:@"Done" style:UIAlertActionStyleCancel handler:nil]];
 sheet.popoverPresentationController.sourceView=self.view;sheet.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(self.view.bounds),CGRectGetMidY(self.view.bounds),1,1);sheet.popoverPresentationController.permittedArrowDirections=0;
 [self presentViewController:sheet animated:YES completion:nil];
}
// Build 116: the Home list lines that open their own screen.
- (void)openMore:(NSString *)key {
 __weak typeof(self) weakSelf=self;
 if([key isEqual:@"auto"]){[self showAutoOptions];return;}
 if([key isEqual:@"pip"]){BOOL off=![NSUserDefaults.standardUserDefaults boolForKey:@"pipOff"];[NSUserDefaults.standardUserDefaults setBool:off forKey:@"pipOff"];[self append:off?@"SMALL WINDOW (PiP) OFF: no small window opens. ScreenLink stays awake in the background with the silent sound and location.":@"SMALL WINDOW (PiP) ON: the small window opens again when you return to ScreenLink."];[self refreshHomeExtras];return;}
 if([key isEqual:@"mapsOn"]||[key isEqual:@"mapsOff"]){BOOL on=[key isEqual:@"mapsOn"];[NSUserDefaults.standardUserDefaults setBool:on forKey:@"mapsOpen"];[self append:on?@"MAPS OPENED by the switch on Home.":@"MAPS CLOSED by the switch on Home: only the video runs."];[self refreshHomeExtras];return;}
 if([key isEqual:@"phonesound"]){BOOL on=![NSUserDefaults.standardUserDefaults boolForKey:@"soundToPhone"];[NSUserDefaults.standardUserDefaults setBool:on forKey:@"soundToPhone"];[self append:on?@"PHONE SOUND ON (new way, build 128): the sound of other apps that iOS sends to ScreenLink over AirPlay is played on the phone speaker.":@"PHONE SOUND OFF: the sound of other apps sent over AirPlay is not played."];[self refreshHomeExtras];return;}
 if([key isEqual:@"keep"]){BOOL on=![NSUserDefaults.standardUserDefaults boolForKey:@"keepPlaying"];[NSUserDefaults.standardUserDefaults setBool:on forKey:@"keepPlaying"];[self append:on?@"KEEP PLAYING ON: a pause or stop from YouTube (for example when a Telegram voice message plays) no longer pauses the car video.":@"KEEP PLAYING OFF: YouTube can pause and stop the car video again."];[self refreshHomeExtras];return;}
 if([key isEqual:@"tiktok"]){Class launcher=NSClassFromString(@"SLTikTokLauncher");if(!launcher)return;
  [(id<SLTikTokLauncherAPI>)launcher setLog:^(NSString *line){dispatch_async(dispatch_get_main_queue(),^{[weakSelf append:line];});}];
  [self presentViewController:[(id<SLTikTokLauncherAPI>)launcher controller] animated:YES completion:nil];return;}
 if([key isEqual:@"waiting"]){Class launcher=NSClassFromString(@"SLWaitingLauncher");if(!launcher)return;
  [self presentViewController:[(id<SLWaitingLauncherAPI>)launcher controller] animated:YES completion:nil];[self append:@"WAITING SCREEN: opened. Files you choose are shown on the car while it waits and while a video loads."];return;}
 if([key isEqual:@"cube"]){UIAlertController *note=[UIAlertController alertControllerWithTitle:@"Orbit Cube" message:@"The cube shows the turns of a ScreenLink Maps route. Maps are closed in this build, so the cube has nothing to show yet." preferredStyle:UIAlertControllerStyleAlert];[note addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:note animated:YES completion:nil];}
}
// Build 116: the waiting screen line and the big picture on Home follow what the user chose.
- (void)refreshHomeExtras {
 [self.dashboard setSubtitle:[NSUserDefaults.standardUserDefaults boolForKey:@"keepPlaying"]?@"On · other apps cannot pause the car video":@"Off · YouTube can pause the car video" forRow:@"keep"];
 [self.dashboard setSubtitle:[NSUserDefaults.standardUserDefaults boolForKey:@"soundToPhone"]?@"On · Messenger, Telegram … play on the phone":@"Off · other apps are silent during AirPlay" forRow:@"phonesound"];
 {BOOL mapsOpen=[NSUserDefaults.standardUserDefaults boolForKey:@"mapsOpen"];[self.dashboard setSubtitle:mapsOpen?@"Open · tap to show the map":@"Closed · video only" forRow:@"maps"];[self.dashboard setMapsSwitch:mapsOpen];[self.dashboard setSubtitle:mapsOpen?@"Shows the turns of a Maps route":@"Needs Maps (closed)" forRow:@"cube"];}
 {NSUserDefaults *d=NSUserDefaults.standardUserDefaults;NSMutableArray *on=[NSMutableArray array];if([d boolForKey:@"autoOpenYouTube"])[on addObject:@"YouTube"];if([d boolForKey:@"autoNextVideo"])[on addObject:@"Next video"];if([d boolForKey:@"autoStartOnOpen"])[on addObject:@"Start"];
  [self.dashboard setSubtitle:on.count?[@"On · " stringByAppendingString:[on componentsJoinedByString:@" · "]]:@"Off · tap to choose" forRow:@"auto"];}
 [self.dashboard setSubtitle:[NSUserDefaults.standardUserDefaults boolForKey:@"pipOff"]?@"Off · stays awake with silent sound":@"On · the small window keeps the app awake" forRow:@"pip"];
 Class store=NSClassFromString(@"SLWaitingStore");if(!store||!self.dashboard)return;
 [self.dashboard setSubtitle:[(id<SLWaitingHomeAPI>)store summary] forRow:@"waiting"];
 NSInteger version=[(id<SLWaitingHomeAPI>)store versionNumber];if(version==self.homeWaitingVersion&&self.homeWaitingLoaded)return;self.homeWaitingVersion=version;self.homeWaitingLoaded=YES;
 NSData *picture=[(id<SLWaitingHomeAPI>)store firstPicture];[self.dashboard showHeroImage:picture.length?[UIImage imageWithData:picture]:nil];
}
- (void)showMaps {
 // Build 125: Maps have a switch. Closed (default): no map system runs, only the video. Open: the phone map,
 // the car map and the cube work as before build 108; the car gives the video first place.
 // Build 135: the switch on the Maps line opens or closes the maps; tapping the line shows the map.
 // A tap while maps are closed opens them and shows the map at once (no questions).
 __weak typeof(self) weakMaps=self;
 if(![NSUserDefaults.standardUserDefaults boolForKey:@"mapsOpen"]){[NSUserDefaults.standardUserDefaults setBool:YES forKey:@"mapsOpen"];[self append:@"MAPS OPENED by tapping Maps on Home."];[self refreshHomeExtras];}
 Class cls=NSClassFromString(@"SLMapsLauncher");if(!cls){[self append:@"ScreenLink Maps is not available in this build."];return;}
 {Class engine=NSClassFromString(@"SLGoogleNav");if(engine)[(id<SLKeepAwakeAPI>)engine setLog:^(NSString *line){dispatch_async(dispatch_get_main_queue(),^{[weakMaps append:line];});}];}
 UIViewController *maps=[(id<SLMapsLauncherAPI>)cls mapsController];if(maps.presentingViewController)return;
 [self presentViewController:maps animated:YES completion:nil];[self append:@"SCREENLINK MAPS: navigation opened. The car screen shows a small map beside the video while you navigate."];
}
- (void)showDeveloper {
 [NSLayoutConstraint deactivateConstraints:self.previewConstraints?:@[]];self.previewConstraints=nil;[self.previewSlot removeFromSuperview];[self.developerStack insertArrangedSubview:self.previewSlot atIndex:MIN(self.previewIndex,self.developerStack.arrangedSubviews.count)];
 self.dashboard.hidden=YES;self.developerScroll.hidden=NO;
}
- (void)updateHome {
 if(!self.dashboard)return;
 [self refreshHomeExtras];
 BOOL busy=self.disconnectFlow.running||self.mediaOnlyRestarting;
 NSString *status=@"Ready to connect",*detail=@"Turn on Personal Hotspot, then tap Start.";
 BOOL sharing=self.receiver.isRunning||self.broadcastArmed;
 if(self.disconnectFlow.running){status=@"Disconnecting…";detail=@"Stopping sharing and ScreenLink VPN. Please keep the app open.";}
 else if(self.userDisconnected){status=self.disconnectNeedsAttention?@"Check disconnect status":@"Disconnected";detail=self.disconnectNeedsAttention?@"Sharing has stopped. VPN or screen broadcast could not be confirmed. Open Developer for details, or try Disconnect All again.":@"Sharing and ScreenLink VPN are off. Tap Start whenever you’re ready.";}
 else if(self.discoveryPolicyDenied){status=@"AirPlay discovery blocked";detail=@"iOS denied local-network discovery. Check Settings → Privacy & Security → Local Network → ScreenLink, then return and tap Start to retry.";}
 else if(self.homeFailure){status=@"Connection needs attention";detail=self.homeFailure;}
 else if(self.mediaOnlyRestarting){status=@"Getting ready…";detail=@"Approve any iOS connection request to continue.";}
 else if(self.broadcastArmed){status=@"Screen broadcast selected";detail=@"Manage this screen-sharing mode in Developer.";}
 else if(self.youtubePiP.active){status=@"Floating video active";detail=@"Your floating video is active. Keep the viewer on your hotspot.";}
 else if(self.receiver.isRunning){status=@"Ready for AirPlay";detail=@"Choose ScreenLink in YouTube’s AirPlay menu, then return here once to prepare PiP.";}
 // Build 106: status light. While sharing, say in plain words whether the car is really connected
 // and, if not, the one thing to do. Green = car connected, yellow = wait / care, red = link broken.
 NSInteger level=0;
 if(self.receiver.isRunning&&!self.broadcastArmed&&!busy&&!self.userDisconnected&&!self.homeFailure.length&&!self.discoveryPolicyDenied){
  NSDictionary *health=[self.receiver linkHealth];double car=[health[@"carSeconds"] doubleValue];
  if(![health[@"vpn"] boolValue]){level=3;status=@"Link to the car is off";detail=@"The 3.3.3.3 link is missing. ScreenLink is reconnecting it by itself. If this stays for a minute, tap Start.";}
  else if(![health[@"hotspot"] boolValue]){level=3;status=@"Hotspot is off or the car left it";detail=@"Turn on Personal Hotspot in iPhone Settings and check that the car’s Wi-Fi shows this iPhone.";}
  else if(self.internetLost){level=2;status=@"No internet on the phone";detail=@"Mobile data is gone. The video continues by itself when it comes back.";}
  else if(NSProcessInfo.processInfo.thermalState>=NSProcessInfoThermalStateSerious){level=2;status=@"Phone is hot";detail=@"Take it off the wireless charger and out of the sun, and close the floating video. Heat can drop the hotspot.";}
  else if(car>12&&[[self.receiver nativeMediaState][@"active"] boolValue]){level=3;status=@"Car is not answering";detail=@"ScreenLink reconnects by itself. Faster: tap the blue Start button. If the car still shows nothing, reload the page in the car.";}
  else if(car<0||car>12){level=2;status=@"Waiting for the car";detail=@"Open car.tesla4khmer.com/video in the car browser.";}
  else if(self.carWarmAt>0&&NSProcessInfo.processInfo.systemUptime-self.carWarmAt<60&&![[self.receiver nativeMediaState][@"active"] boolValue]){level=1;status=@"Car ready";detail=@"Choose your video now: in YouTube tap the TV icon → ScreenLink VPN Phone. It starts fast.";}
  else{level=1;status=@"Car connected";detail=self.youtubePiP.active?@"Floating video is on. You can close it; ScreenLink stays awake without it.":@"Choose ScreenLink in YouTube’s AirPlay menu. You can leave this app; it stays awake.";}
 }
 self.dashboard.healthLevel=level;self.dashboard.screenPreview=self.broadcastArmed;
 [self.dashboard showStatus:status detail:detail busy:busy sharing:sharing disconnecting:self.disconnectFlow.running attention:self.disconnectNeedsAttention||self.discoveryPolicyDenied||self.homeFailure.length>0];
}
// Build 106: every 5 s while sharing (also in the background, the app stays awake since 105):
// rebind dead listeners, bring the 3.3.3.3 link back, and refresh the status light.
- (void)startHealthWatch {
 if(!self.healthTimer){self.healthTimer=[NSTimer timerWithTimeInterval:5 target:self selector:@selector(healthTick) userInfo:nil repeats:YES];[NSRunLoop.mainRunLoop addTimer:self.healthTimer forMode:NSRunLoopCommonModes];}
 if(!self.internetMonitor){nw_path_monitor_t monitor=nw_path_monitor_create();self.internetMonitor=monitor;__weak typeof(self) weak=self;nw_path_monitor_set_queue(monitor,dispatch_get_main_queue());
  nw_path_monitor_set_update_handler(monitor,^(nw_path_t path){typeof(self) owner=weak;if(!owner)return;BOOL lost=nw_path_get_status(path)!=nw_path_status_satisfied;if(lost==owner.internetLost)return;owner.internetLost=lost;
   if(lost)[owner append:@"PHONE INTERNET LOST: mobile data is gone. The receiver and the car link are kept; video continues when it returns."];
   else{owner.receiver.internetBackCount=owner.receiver.internetBackCount+1;[owner append:@"PHONE INTERNET BACK: the car is told to retry the video now."];}
   [owner updateHome];});
  nw_path_monitor_start(monitor);}
}
- (void)stopHealthWatch {[self.healthTimer invalidate];self.healthTimer=nil;if(self.internetMonitor){nw_path_monitor_cancel(self.internetMonitor);self.internetMonitor=nil;}self.internetLost=NO;self.vpnMissingChecks=0;}
// Build 142: reconnect the car without closing the app (what closing and opening ScreenLink used to do):
// restart dead listeners, publish AirPlay again, and let the car page back in without asking for approval.
- (void)fixCarLink:(NSString *)why {
 if(!self.receiver.isRunning)return;self.lastCarFix=NSProcessInfo.processInfo.systemUptime;
 BOOL ok=[self.receiver resumeListenersIfNeeded];[self.receiver refreshDiscovery];[self.receiver authorizeNextLocalViewer];
 [self append:[NSString stringWithFormat:@"CAR RECONNECT (%@): listeners %@, AirPlay published again, the car page may come back in without approval. If the car still shows nothing, reload the page in the car.",why,ok?@"OK":@"could not all restart"]];
}
- (void)healthTick {
    SLPhoneMusicSharing(self.receiver.isRunning);
 if(!self.receiver.isRunning||self.userDisconnected||self.disconnectFlow.running||self.broadcastArmed){[self updateHome];return;}
 [self.receiver resumeListenersIfNeeded];
 // Build 142: YouTube handed a video over but the car page has said nothing for 20 s: fix it by itself (at most once a minute).
 {NSDictionary *health=[self.receiver linkHealth];double car=[health[@"carSeconds"] doubleValue];BOOL media=[[self.receiver nativeMediaState][@"active"] boolValue];NSTimeInterval now=NSProcessInfo.processInfo.systemUptime;
  if(media&&[health[@"hotspot"] boolValue]&&car>12){if(!self.carStuckSince)self.carStuckSince=now;}else self.carStuckSince=0;
  if(self.carStuckSince&&now-self.carStuckSince>=20&&now-self.lastCarFix>60){[self append:@"CAR STUCK: YouTube handed the video over, but the car page has not asked for anything for 20 s."];[self fixCarLink:@"automatic"];}
  // Build 146: "car arrived" warm-up. When the car page comes back after being away (car asleep, Wi-Fi off), wake
  // everything at once: listeners, AirPlay in YouTube's list, and the phone's mobile internet + YouTube connections.
  // While the car waits with no video, keep the YouTube connections warm, so the first video starts like the second.
  BOOL hotspot=[health[@"hotspot"] boolValue];
  // Build 154: deep auto-reconnect. When the hotspot is ON but the car has not reached the phone for ~90 s
  // (the Wi-Fi dropped and came back, but the car page is stuck "connecting to phone"), do what restarting the
  // app used to do: reconnect the VPN and rebuild the listeners. At most once every 150 s. This never runs when
  // the car is simply off the hotspot (nothing to reconnect to).
  {BOOL carLost=hotspot&&(car<0||car>15);if(carLost){if(!self.carLostSince)self.carLostSince=now;}else self.carLostSince=0;
   if(self.carLostSince&&now-self.carLostSince>=90&&now-self.deepFixAt>150&&!self.mediaOnlyRestarting){self.deepFixAt=now;
    [self append:@"CAR DEEP RECONNECT: the car still cannot reach the phone. Rebuilding the link (VPN + listeners), the way restarting the app does. The car should come back on its own."];
    __weak typeof(self) weak=self;[self.vpn connectRouteProbe:^(BOOL ok){typeof(self) owner=weak;if(!owner)return;
     [owner.receiver resumeListenersIfNeeded];[owner.receiver refreshDiscovery];[owner.receiver authorizeNextLocalViewer];
     [owner append:ok?@"CAR DEEP RECONNECT done: VPN back, listeners rebuilt. If the car still shows nothing, reload the page in the car.":@"CAR DEEP RECONNECT: the VPN could not reconnect; tap Start if the car stays blank."];[owner updateHome];}];}}
  // Build 150 trip timer: the car joined the Hotspot / the car page talks to the phone.
  if(hotspot&&!self.tripHotspot){[self tripBegin:@"the car joined the Hotspot"];[self tripMark:@"car"];}self.tripHotspot=hotspot;
  if(hotspot&&car>=0&&car<=6)[self tripMark:@"page"];
  if(!hotspot||car<0||car>30)self.carAway=YES;
  else if(car<=6){
   if(self.carAway){self.carAway=NO;
    if(!media){BOOL ok=[self.receiver resumeListenersIfNeeded];[self.receiver refreshDiscovery];[self append:[NSString stringWithFormat:@"CAR ARRIVED: the car page is back. Woke the phone side (listeners %@, AirPlay shown again) and started the warm-up.",ok?@"OK":@"could not all restart"]];}
    self.carWarmAt=0;}
   if(!media&&now-self.carWarmAt>=25){BOOL first=self.carWarmAt==0;self.carWarmAt=now;
    SLWarmDownloads(@[[NSURL URLWithString:@"https://www.youtube.com/generate_204"],[NSURL URLWithString:@"https://manifest.googlevideo.com/generate_204"],[NSURL URLWithString:@"https://redirector.googlevideo.com/generate_204"]]);
    if(first)[self append:@"WARM-UP: phone internet and YouTube connections are awake. Home shows Car ready."];}
  }}
 if(![[self.receiver linkHealth][@"vpn"] boolValue]){self.vpnMissingChecks++;NSTimeInterval now=NSProcessInfo.processInfo.systemUptime;
  if(self.vpnMissingChecks>=2&&now-self.lastVPNRepair>30&&!self.mediaOnlyRestarting){self.lastVPNRepair=now;[self append:@"SELF-REPAIR: the 3.3.3.3 link is missing. Reconnecting ScreenLink VPN; the receiver keeps running."];
   __weak typeof(self) weak=self;[self.vpn connectRouteProbe:^(BOOL ok){typeof(self) owner=weak;if(!owner)return;[owner append:ok?@"SELF-REPAIR: ScreenLink VPN is back.":@"SELF-REPAIR: ScreenLink VPN could not reconnect. Open ScreenLink and tap Start."];if(ok&&owner.receiver.isRunning)[owner.receiver refreshDiscovery];[owner updateHome];}];}
 }else self.vpnMissingChecks=0;
 [self updateHome];
}
- (void)startHome {[SLStreamNotifier requestPermission];
 if(![self permitExplicitStart])return;if(self.receiver.isRunning&&self.receiver.mediaOnly)[self fixCarLink:@"Start button"];[self startYouTubePiP];[self updateHome];
 if([NSUserDefaults.standardUserDefaults boolForKey:@"autoOpenYouTube"])[self openYouTubeWhenReady:0];
}
// Build 178: "Open YouTube after Start". Waits until ScreenLink is ready on AirPlay (and the small window had
// a moment to start), then opens YouTube once. Gives up after about 20 seconds.
- (void)openYouTubeWhenReady:(NSInteger)tries {
 if(self.userDisconnected||self.disconnectFlow.running)return;
 if(!(self.receiver.isRunning&&self.receiver.mediaOnly)){if(tries<40)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.5*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[self openYouTubeWhenReady:tries+1];});else [self append:@"AUTO YOUTUBE: ScreenLink was not ready in 20 s, so YouTube was not opened."];return;}
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(1.8*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
  if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
  [self append:@"AUTO YOUTUBE: opening YouTube. Choose ScreenLink in YouTube's AirPlay menu if it is not chosen yet."];
  [UIApplication.sharedApplication openURL:[NSURL URLWithString:@"youtube://"] options:@{} completionHandler:^(BOOL ok){if(!ok)[UIApplication.sharedApplication openURL:[NSURL URLWithString:@"https://m.youtube.com"] options:@{} completionHandler:nil];}];});
}
- (void)stopOwnBroadcast:(NSUInteger)remaining completion:(void (^)(BOOL))completion {
 NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"http://127.0.0.1:8080/local/owner"]];request.timeoutInterval=1;request.cachePolicy=NSURLRequestReloadIgnoringLocalCacheData;[request setValue:@"app" forHTTPHeaderField:@"X-ScreenLink-Control"];
 [[self.disconnectSession dataTaskWithRequest:request completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){dispatch_async(dispatch_get_main_queue(),^{
  if(!self.disconnectFlow.running)return;
  if(error.code==NSURLErrorCannotConnectToHost){completion(YES);return;}
  NSDictionary *owner=data.length?[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]:nil;
  if(!error&&[(NSHTTPURLResponse *)response statusCode]==200&&[owner[@"broadcast"] boolValue]){
   NSMutableURLRequest *stop=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"http://127.0.0.1:8080/local/broadcast/stop"]];stop.HTTPMethod=@"POST";stop.timeoutInterval=1;[stop setValue:@"app" forHTTPHeaderField:@"X-ScreenLink-Control"];[[self.disconnectSession dataTaskWithRequest:stop] resume];
  }
  if(!remaining){[self append:@"DISCONNECT NOT CONFIRMED: screen broadcast listener still present or loopback check unavailable. Stop any active ScreenLink broadcast in Control Center."];completion(NO);return;}
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.25*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[self stopOwnBroadcast:remaining-1 completion:completion];});
 });}] resume];
}
- (void)stopPresentedSessions:(UIViewController *)controller {
 if(!controller)return;
 for(UIViewController *child in controller.childViewControllers)[self stopPresentedSessions:child];
 [self stopPresentedSessions:controller.presentedViewController];
 if([controller respondsToSelector:@selector(stopForDisconnectAll)])[(id<SLSessionDisconnectAPI>)controller stopForDisconnectAll];
}
- (void)disconnectAll {
 [self loadViewIfNeeded];if(self.disconnectFlow.running)return;
 id delegate=UIApplication.sharedApplication.delegate;if([delegate respondsToSelector:@selector(cancelPendingWidgetAction)])[(id<SLPendingWidgetAPI>)delegate cancelPendingWidgetAction];
 self.userDisconnected=YES;self.disconnectNeedsAttention=NO;self.homeFailure=nil;[NSUserDefaults.standardUserDefaults setBool:YES forKey:@"manualDisconnected"];
 self.disconnectSession=[NSURLSession sessionWithConfiguration:NSURLSessionConfiguration.ephemeralSessionConfiguration];
 [self.disconnectFlow runStopSources:^{
  self.quickStartPending=NO;self.broadcastChecking=NO;[self stopPresentedSessions:self.presentedViewController];[self stop];[self.broadcastTimer invalidate];self.broadcastTimer=nil;
  self.networkProbe.delegate=nil;[self.networkProbe stop];self.networkProbe=nil;
  [self dismissViewControllerAnimated:YES completion:nil];[self showHome];[self updateHome];
 } broadcast:^(void(^reply)(BOOL)){[self stopOwnBroadcast:20 completion:reply];}
 vpn:^(void(^reply)(BOOL)){[self.vpn disconnectWithCompletion:reply];}
 completion:^(BOOL confirmed){
  [self.disconnectSession invalidateAndCancel];self.disconnectSession=nil;
  self.disconnectNeedsAttention=!confirmed;self.localViewerStatus.text=confirmed?@"Disconnected":@"Disconnect not fully confirmed";
  SLPhoneMusicSharing(NO);
  [self append:confirmed?@"DISCONNECT ALL CONFIRMED: sharing, PiP, viewer sessions, background tasks and ScreenLink VPN stopped. Auto-resume is disabled; saved VPN configuration retained.":@"Sharing stopped; complete disconnect could not be confirmed. Check the VPN/broadcast status before starting again."];
  [self updateHome];
 }];
 [self updateHome];
}
- (void)requestLocalNetwork {
    if(self.userDisconnected||self.networkProbe||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    self.networkProbe=[NSNetServiceBrowser new];self.networkProbe.delegate=self;
    [self.networkProbe searchForServicesOfType:@"_airplay._tcp." inDomain:@"local."];
    [self append:@"LOCAL NETWORK PREFLIGHT: allow ScreenLink Local Network access if iOS asks before leaving this app. A background broadcast extension cannot show that permission alert. This browse is not proof of Tesla connectivity."];
}
- (void)netServiceBrowser:(NSNetServiceBrowser *)browser didNotSearch:(NSDictionary<NSString *,NSNumber *> *)error {
    [self append:[NSString stringWithFormat:@"LOCAL NETWORK PREFLIGHT FAILED: %@. Check iPhone Settings → Privacy & Security → Local Network → ScreenLink. No permission grant is inferred.",error]];
}
- (void)append:(NSString *)s { if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self append:s];});return;}[SLStreamNotifier handleLogMessage:s appActive:UIApplication.sharedApplication.applicationState==UIApplicationStateActive];
 // Build 90: YouTube sometimes treats ScreenLink as a speaker (AirPlay sound only, no MEDIA PLAY REQUEST).
 // Then the car gets no new video and PiP holds the old one. Tell the user how to fix it.
 // Build 144: buzz the phone when something needs the user: YouTube sent only sound, or the car left the Wi-Fi.
 if([s hasPrefix:@"YOUTUBE SENT SOUND ONLY"]||[s hasPrefix:@"CAR LEFT THE WI-FI"])AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);
 if([s hasPrefix:@"WEBSITE BACK"]){self.carLeftWarned=NO;if([self.homeFailure hasPrefix:@"Car left"]){self.homeFailure=nil;[self updateHome];}}
 else if([s hasPrefix:@"WEBSITE STILL LOST"]&&!self.carLeftWarned){self.carLeftWarned=YES;BOOL off=[s containsString:@"Personal Hotspot: OFF"];
  self.homeFailure=off?@"Car left the Wi-Fi. Check the car’s Wi-Fi icon and join this iPhone again. The video goes on when it is back.":@"Car left the Wi-Fi or its browser stopped. Check the car’s Wi-Fi icon. If it shows this iPhone, reload the page in the car.";
  __weak Controller *weakSelf=self;dispatch_async(dispatch_get_main_queue(),^{[weakSelf append:off?@"CAR LEFT THE WI-FI: the car is not on the Personal Hotspot any more.":@"CAR LEFT THE WI-FI: the car stopped talking to the phone (the hotspot is still on)."];});}
 // Build 149: the internet cannot keep up with 4K / 1440p. Ask once per video; never switch by itself.
 if([s hasPrefix:@"INTERNET TOO SLOW FOR"]&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&!self.presentedViewController){
  NSString *which=[s hasPrefix:@"INTERNET TOO SLOW FOR 4K"]?@"4K":@"1440p";
  UIAlertController *ask=[UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Internet too slow for %@",which] message:@"The car has to wait for the video. Auto quality is about 4 times lighter and plays without waiting." preferredStyle:UIAlertControllerStyleAlert];
  __weak Controller *weakSelf=self;[ask addAction:[UIAlertAction actionWithTitle:@"Use Auto" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){Controller *owner=weakSelf;if(owner.dashboard.playerAction)owner.dashboard.playerAction(@{@"quality":@"auto"});[owner append:@"QUALITY: switched to Auto from the slow-internet message."];}]];
  [ask addAction:[UIAlertAction actionWithTitle:[@"Keep " stringByAppendingString:which] style:UIAlertActionStyleCancel handler:nil]];
  dispatch_async(dispatch_get_main_queue(),^{if(!weakSelf.presentedViewController)[weakSelf presentViewController:ask animated:YES completion:nil];});}
 [self saveLogLine:[NSString stringWithFormat:@"%@ %@\n",[NSDate date],s]];[self tripWatchLine:s];
 if([s hasPrefix:@"MEDIA PLAY REQUEST"]){self.soundOnlyCheck++;if([self.homeFailure hasPrefix:@"YouTube sent sound only"]){self.homeFailure=nil;[self updateHome];}}
 else if([s hasPrefix:@"raop_rtp starting audio"]&&self.receiver.mediaOnly){NSUInteger check=++self.soundOnlyCheck;__weak Controller *weakSelf=self;
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(5*NSEC_PER_SEC)),dispatch_get_main_queue(),^{Controller *owner=weakSelf;
   if(!owner||check!=owner.soundOnlyCheck||!owner.receiver.isRunning||[[owner.receiver nativeMediaState][@"active"] boolValue])return;
   owner.homeFailure=@"YouTube sent sound only, so the car gets no video. Pick ScreenLink from the TV icon inside YouTube (at the top of the video), not from Control Center.";[owner updateHome];
   [owner append:@"YOUTUBE SENT SOUND ONLY: YouTube is using ScreenLink as a speaker (AirPlay audio), so the car gets no new video and PiP keeps the old one. In YouTube, tap AirPlay and choose ScreenLink VPN Phone again, or start the video again."];});}[self updateHome];self.text.text=[self.text.text stringByAppendingFormat:@"\n%@ %@\n",[NSDate date],s];if(self.text.text.length>24000)self.text.text=[self.text.text substringFromIndex:self.text.text.length-18000];[self.text scrollRangeToVisible:NSMakeRange(self.text.text.length,0)]; }
- (void)widgetDiagnostics {
 Class cls=NSClassFromString(@"SLWidgetActivity");
 if([cls respondsToSelector:@selector(widgetDiagnostics)])[self append:[(id<SLWidgetActivityAPI>)cls widgetDiagnostics]];
 else [self append:@"Widget diagnostic bridge missing from signed app."];
}
- (void)prepareYouTubePiP {
 if(!self.youtubePiPRequested||!self.receiver.mediaOnly||!self.receiver.isRunning)return;
 NSDictionary *state=[self.receiver nativeMediaState];
 if(!self.youtubePiP&&UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
 if(!self.youtubePiP){
  YouTubePiP *view=[[YouTubePiP alloc]initWithFrame:self.previewSlot.bounds];view.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.youtubePiP=view;[self.previewSlot addSubview:view];
  __weak Controller *weak=self;view.status=^(NSString *message){[weak append:message];};
  view.activityChanged=^(BOOL active){Controller *owner=weak;if(!owner)return;if(active){[owner endGrace];[owner.session finish];SLActivityStatus(@"PLAYING · PiP",YES);owner.localViewerStatus.text=@"PiP ACTIVE";}else{if(!owner.session.active&&UIApplication.sharedApplication.applicationState==UIApplicationStateBackground)[owner beginGrace];}};
 }
 [self.youtubePiP updateState:state];
}
- (void)startYouTubePiP {
 if(![self permitExplicitStart])return;
 if(!self.receiver.isRunning||!self.receiver.mediaOnly){[self startYouTubeNoRecordingWithPiP:YES];return;}
 if(![self.receiver resumeListenersIfNeeded]){self.localViewerStatus.text=@"Receiver connection recovery failed. Copy test log.";return;}
 [self.receiver refreshDiscovery];
 self.youtubePiPRequested=YES;
 [self prepareYouTubePiP];
 if(!self.youtubePiP){[self append:@"Return to ScreenLink to prepare its PiP window. No recording starts."];return;}
 [self.youtubePiP startFloating];
}
- (void)startFromWidget {[self loadViewIfNeeded];[self showHome];[self startHome];}
- (void)startYouTubeNoRecording {[self startYouTubeNoRecordingWithPiP:NO];}
- (void)startYouTubeNoRecordingWithPiP:(BOOL)requestPiP {if(![self permitExplicitStart])return;if(self.mediaOnlyRestarting)return;if(self.receiver.isRunning&&self.receiver.mediaOnly){if(requestPiP){[self startYouTubePiP];return;}self.youtubePiPRequested=NO;[self.youtubePiP reset];[self.youtubePiP removeFromSuperview];self.youtubePiP=nil;[NSUserDefaults.standardUserDefaults setBool:YES forKey:@"resumeYouTubeOnReturn"];[self resumeYouTubeOnReturn];[self append:@"YouTube receiver is already running. Keeping its AirPlay and viewer sessions; no recording or PiP is started."];return;}self.mediaOnlyRestarting=YES;NSUInteger generation=self.mediaStartGeneration;[self requestLocalNetwork];self.quickStartPending=NO;[self.vpn connectRouteProbe:^(BOOL ok){if(generation!=self.mediaStartGeneration||!self.mediaOnlyRestarting)return;if(!ok){self.mediaOnlyRestarting=NO;return;}[self stop];self.youtubePiPRequested=requestPiP;self.mediaOnlyRestarting=YES;[NSUserDefaults.standardUserDefaults setBool:YES forKey:@"resumeYouTubeOnReturn"];self.discoveryMode.selectedSegmentIndex=0;[self startMediaOnlyWhenFree:20 generation:self.mediaStartGeneration];}];}
- (void)resumeYouTubeOnReturn {
 if(self.userDisconnected||self.disconnectFlow.running||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||self.mediaOnlyRestarting||![NSUserDefaults.standardUserDefaults boolForKey:@"resumeYouTubeOnReturn"])return;
 if(!self.receiver.isRunning||!self.receiver.mediaOnly){BOOL resumePiP=self.youtubePiPRequested;[self startYouTubeNoRecordingWithPiP:resumePiP];return;}
 if(![self.receiver resumeListenersIfNeeded]){self.localViewerStatus.text=@"Restoring receiver connection…";return;}
 if(self.youtubePiPRequested){[self prepareYouTubePiP];[self.youtubePiP resumeAfterForeground];}
 [self.receiver refreshDiscovery];
 if((self.youtubePiP.active||self.session.active)&&self.vpn.connected)return;
 self.mediaOnlyRestarting=YES;NSUInteger generation=self.mediaStartGeneration;[self.vpn connectRouteProbe:^(BOOL ok){if(generation!=self.mediaStartGeneration)return;self.mediaOnlyRestarting=NO;if(!ok)return;[self.receiver refreshDiscovery];if(!self.youtubePiP.active&&!self.session.active){self.session.allowWaitingForVideo=YES;[self.session start];}self.localViewerStatus.text=self.youtubePiP.active?@"PiP ACTIVE":(self.session.active?@"READY":@"Restarting background session…");[self append:@"RESUMING YOUTUBE: foreground return requested a new timed session. The existing receiver, viewer authorization and media state are preserved. If YouTube released AirPlay, select ScreenLink VPN Phone again in YouTube."];}];
}
- (void)startMediaOnlyWhenFree:(NSUInteger)attempts generation:(NSUInteger)generation {
 NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"http://127.0.0.1:8080/local/owner"]];[request setValue:@"app" forHTTPHeaderField:@"X-ScreenLink-Control"];request.timeoutInterval=1;
 [[NSURLSession.sharedSession dataTaskWithRequest:request completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){dispatch_async(dispatch_get_main_queue(),^{
 if(generation!=self.mediaStartGeneration||!self.mediaOnlyRestarting)return;
 if(!error&&[(NSHTTPURLResponse *)response statusCode]==200){if(attempts)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(0.5*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[self startMediaOnlyWhenFree:attempts-1 generation:generation];});else {self.mediaOnlyRestarting=NO;self.localViewerStatus.text=@"Stop the previous broadcast and retry.";}return;}
 [self.receiver prepareMediaOnly];[self startReceiver];self.mediaOnlyRestarting=NO;if(!self.receiver.isRunning){self.localViewerStatus.text=@"Receiver could not start.";return;}[self.receiver authorizeNextLocalViewer];self.session.allowWaitingForVideo=YES;[self.session start];self.localViewerStatus.text=self.session.active?@"READY":@"Wait for BACKGROUND SESSION ACTIVE before opening YouTube.";UIPasteboard.generalPasteboard.string=@"https://car.tesla4khmer.com/video";[self append:@"YOUTUBE ONLY: no ReplayKit recording, no screen encoder. Open https://car.tesla4khmer.com/video. Website connects automatically. This uses a bounded background session; if iOS rejects or ends it, return to ScreenLink to resume. PiP is optional and user requested. There is no automatic recording fallback."];if(self.youtubePiPRequested){[self prepareYouTubePiP];[self.youtubePiP startFloating];}
 });}] resume];
}
- (void)quickStart {
 if(![self permitExplicitStart])return;NSUInteger generation=self.mediaStartGeneration;
 [self requestLocalNetwork];self.youtubePiPRequested=NO;[self.youtubePiP reset];[self.youtubePiP removeFromSuperview];self.youtubePiP=nil;
 [self.vpn connectRouteProbe:^(BOOL ok){if(!ok||generation!=self.mediaStartGeneration||self.userDisconnected)return;self.quickStartPending=YES;self.broadcastYouTubeOnly=NO;[self prepareBroadcast];
  for(UIView *view in self.broadcastPicker.subviews)if([view isKindOfClass:UIButton.class])[(UIButton *)view sendActionsForControlEvents:UIControlEventTouchUpInside];
 }];
}
- (void)youtubeOnlyWebsite {UIPasteboard.generalPasteboard.string=@"https://car.tesla4khmer.com/video";[self append:@"YouTube viewer link copied: https://car.tesla4khmer.com/video. Start YouTube · no recording on this phone. Copying the link never starts recording."];}
- (void)youtubeWebsite {[self presentWebsite:NO];}
- (void)presentWebsite:(BOOL)youtubeOnly {if(youtubeOnly){[self youtubeOnlyWebsite];return;}[self requestLocalNetwork];[self prepareBroadcast];SLMediaController *controller=[SLMediaController new];controller.youtubeOnly=youtubeOnly;controller.broadcastExtensionIdentifier=self.broadcastPicker.preferredExtension;controller.modalPresentationStyle=UIModalPresentationFullScreen;[self presentViewController:controller animated:YES completion:nil];}
- (void)rtcPrototype {[self requestLocalNetwork];RTCPrototypeController *controller=[RTCPrototypeController new];controller.modalPresentationStyle=UIModalPresentationFullScreen;[self presentViewController:controller animated:YES completion:nil];}
- (void)discoveryChanged {
    if(self.receiver.isRunning){self.discoveryMode.selectedSegmentIndex=2-self.receiver.discoveryMode;[self append:@"Stop sharing before changing discovery mode."];return;}
    [NSUserDefaults.standardUserDefaults setInteger:2-self.discoveryMode.selectedSegmentIndex forKey:@"discoveryMode"];
}
- (void)profileChanged {
    [NSUserDefaults.standardUserDefaults setInteger:self.videoProfile.selectedSegmentIndex forKey:@"videoProfile"];
    self.receiver.videoProfile=self.videoProfile.selectedSegmentIndex;
}
- (void)refreshDiscovery { [self.receiver refreshDiscovery]; }
- (void)prepareBroadcast {
    if(![self permitExplicitStart])return;NSUInteger generation=self.mediaStartGeneration;
    if(@available(iOS 16.0,*)){}else{[self append:@"The screen broadcast encoder requires iOS 16 or later. Normal AirPlay remains available."];return;}
    NSString *identifier=nil;
    for(NSURL *url in [NSFileManager.defaultManager contentsOfDirectoryAtURL:NSBundle.mainBundle.builtInPlugInsURL includingPropertiesForKeys:nil options:0 error:nil]){NSBundle *bundle=[NSBundle bundleWithURL:url];if([bundle.infoDictionary[@"NSExtension"][@"NSExtensionPointIdentifier"] isEqual:@"com.apple.broadcast-services-upload"]){identifier=bundle.bundleIdentifier;break;}}
    if(!identifier){[self append:@"Screen broadcast extension is missing. Re-sign the full IPA keeping BOTH the VPN and screen broadcast extensions."];return;}
    if(self.broadcastArmed){self.broadcastPicker.preferredExtension=identifier;self.broadcastPicker.hidden=NO;[self probeBroadcast];[self append:@"Screen broadcast mode is already selected. Use the round system button to inspect or restart capture. Stop sharing exits this mode."];return;}
    self.discoveryMode.selectedSegmentIndex=0;
    [self.vpn connect:^(BOOL ok){if(!ok||generation!=self.mediaStartGeneration||self.userDisconnected)return;
        [self stop];self.broadcastArmed=YES;[NSUserDefaults.standardUserDefaults setBool:YES forKey:@"screenBroadcastArmed"];
        self.broadcastPicker.preferredExtension=identifier;self.broadcastPicker.hidden=NO;self.lastBroadcastLine=nil;
        [self append:@"Tap the round system broadcast button above, select ScreenLink Screen, then Start Broadcast. Wait for SCREEN BROADCAST ACTIVE, select ScreenLink VPN Phone in YouTube AirPlay, and open Google Maps. The website shows your whole current screen, including other apps if you switch. Keep the phone unlocked. Stop through Control Center or Stop sharing here. This mode hosts AirPlay and the viewer in the broadcast extension; simultaneous YouTube AirPlay still needs your iPhone test."];
        [self links];
    }];
}
- (void)probeBroadcast {
    [self updateHome];if(self.userDisconnected||self.disconnectFlow.running)return;NSUInteger generation=self.mediaStartGeneration;
    [self prepareYouTubePiP];
    if(self.receiver.mediaOnly&&self.receiver.isRunning)SLActivityStatus(self.youtubePiP.active?@"PLAYING · PiP":self.session.active?(self.receiver.videoIsLive?@"PLAYING":@"READY"):@"Return to ScreenLink",self.session.active||self.youtubePiP.active);
    if((!self.broadcastArmed&&!(self.receiver.mediaOnly&&self.receiver.isRunning))||self.broadcastChecking||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    self.broadcastChecking=YES;NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"http://127.0.0.1:8080/local/owner"]];[request setValue:@"app" forHTTPHeaderField:@"X-ScreenLink-Control"];request.timeoutInterval=2;request.cachePolicy=NSURLRequestReloadIgnoringLocalCacheData;
    [[NSURLSession.sharedSession dataTaskWithRequest:request completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){dispatch_async(dispatch_get_main_queue(),^{
        if(generation!=self.mediaStartGeneration||self.userDisconnected)return;self.broadcastChecking=NO;if((!self.broadcastArmed&&!(self.receiver.mediaOnly&&self.receiver.isRunning))||!data.length){self.localViewerRequestID=nil;self.localViewerApprove.enabled=NO;self.localViewerReject.enabled=NO;return;}NSDictionary *owner=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];if(![owner isKindOfClass:NSDictionary.class]||(![owner[@"broadcast"] boolValue]&&![owner[@"mediaOnly"] boolValue]))return;
        [self.dashboard showPlayerState:owner[@"mediaState"]];
        if(self.quickStartPending){self.quickStartPending=NO;[self localViewerDecision:@"automatic"];}
        NSDictionary *local=[owner[@"localViewer"] isKindOfClass:NSDictionary.class]?owner[@"localViewer"]:@{};BOOL pending=[local[@"phase"] isEqual:@"pending"];self.localViewerRequestID=pending?local[@"requestID"]:nil;self.localViewerApprove.enabled=pending;self.localViewerReject.enabled=pending;
        [self updateApprovalPopup:pending requestID:local[@"requestID"]];
        self.localViewerStatus.text=([owner[@"screenLocked"] boolValue]&&[local[@"automatic"] boolValue])?@"YOUTUBE READY · SCREEN LOCKED":[local[@"phase"] isEqual:@"approved"]?@"CONNECTED":([local[@"automatic"] boolValue]?@"READY":@"Start ScreenLink");
        self.broadcastToken=owner[@"token"];NSArray *logs=[owner[@"logs"] isKindOfClass:NSArray.class]?owner[@"logs"]:@[];NSUInteger begin=0;if(self.lastBroadcastLine){NSUInteger last=[logs indexOfObject:self.lastBroadcastLine];begin=last==NSNotFound?(logs.count>10?logs.count-10:0):last+1;}
        for(NSUInteger i=begin;i<logs.count;i++)[self append:[@"BROADCAST: " stringByAppendingString:logs[i]]];self.lastBroadcastLine=logs.lastObject;
    });}] resume];
}
// Build 152: when a car viewer is waiting for approval, show Approve / Reject right on Home, so the user does
// not have to open Developer. The popup follows the pending state: it appears when a viewer waits and goes away
// by itself when the viewer is approved, rejected or gone.
- (void)updateApprovalPopup:(BOOL)pending requestID:(NSString *)requestID {
    BOOL active=UIApplication.sharedApplication.applicationState==UIApplicationStateActive;
    if(!pending||!active||self.userDisconnected||!requestID.length){if(self.approvalPopup){[self.approvalPopup dismissViewControllerAnimated:YES completion:nil];self.approvalPopup=nil;self.approvalPopupForID=nil;}return;}
    if(self.approvalPopup&&[self.approvalPopupForID isEqual:requestID])return;   // already showing for this viewer
    if(self.approvalPopup){[self.approvalPopup dismissViewControllerAnimated:NO completion:nil];self.approvalPopup=nil;}
    if(self.presentedViewController)return;   // some other sheet is up; try again on the next poll
    UIAlertController *ask=[UIAlertController alertControllerWithTitle:@"Car wants to connect" message:@"The car screen is asking to show your video. Allow it?" preferredStyle:UIAlertControllerStyleAlert];
    __weak Controller *weak=self;
    [ask addAction:[UIAlertAction actionWithTitle:@"Allow" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){Controller *o=weak;o.approvalPopup=nil;o.approvalPopupForID=nil;[o approveLocalViewer];}]];
    [ask addAction:[UIAlertAction actionWithTitle:@"Not now" style:UIAlertActionStyleCancel handler:^(UIAlertAction *a){Controller *o=weak;o.approvalPopup=nil;o.approvalPopupForID=nil;[o rejectLocalViewer];}]];
    self.approvalPopup=ask;self.approvalPopupForID=requestID;
    [[[UIImpactFeedbackGenerator alloc]initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
    [self presentViewController:ask animated:YES completion:nil];
}
- (void)approveLocalViewer { [self localViewerDecision:@"approve"]; }
- (void)rejectLocalViewer { [self localViewerDecision:@"reject"]; }
- (void)disconnectLocalViewer { [self localViewerDecision:@"disconnect"]; }
- (void)localViewerDecision:(NSString *)action {
    if(self.userDisconnected)return;NSUInteger generation=self.mediaStartGeneration;
    if(!self.broadcastArmed&&!(self.receiver.isRunning&&self.receiver.mediaOnly)){[self append:@"Start ScreenLink before connecting a local viewer. No screen recording is required for YouTube."];return;}
    if(![action isEqual:@"disconnect"]&&![action isEqual:@"automatic"]&&!self.localViewerRequestID.length)return;
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"http://127.0.0.1:8080/local/viewer/decision"]];request.HTTPMethod=@"POST";request.timeoutInterval=2;[request setValue:@"app" forHTTPHeaderField:@"X-ScreenLink-Control"];[request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];request.HTTPBody=[NSJSONSerialization dataWithJSONObject:@{@"action":action,@"requestID":self.localViewerRequestID?:@"",@"youtubeOnly":@(self.receiver.mediaOnly||self.broadcastYouTubeOnly)} options:0 error:nil];
    self.localViewerApprove.enabled=NO;self.localViewerReject.enabled=NO;
    [[NSURLSession.sharedSession dataTaskWithRequest:request completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){dispatch_async(dispatch_get_main_queue(),^{
        if(generation!=self.mediaStartGeneration||self.userDisconnected)return;
        if(error||[(NSHTTPURLResponse *)response statusCode]!=200)[self append:@"Local viewer decision was not confirmed. Keep phone screen hidden and retry after status refresh."];
        if([action isEqual:@"automatic"]&&!error&&[(NSHTTPURLResponse *)response statusCode]==200)self.localViewerStatus.text=self.broadcastYouTubeOnly?@"YOUTUBE READY · SCREEN LOCKED":@"READY";else [self probeBroadcast];
    });}] resume];
}
- (void)stopBroadcast {
    if(!self.broadcastArmed)return;NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"http://127.0.0.1:8080/local/broadcast/stop"]];request.HTTPMethod=@"POST";[request setValue:@"app" forHTTPHeaderField:@"X-ScreenLink-Control"];request.timeoutInterval=2;[[NSURLSession.sharedSession dataTaskWithRequest:request] resume];
    self.localViewerRequestID=nil;self.localViewerApprove.enabled=NO;self.localViewerReject.enabled=NO;self.localViewerStatus.text=@"Local alias viewer: stopped.";
    self.broadcastArmed=NO;self.broadcastPicker.hidden=YES;self.broadcastToken=nil;[NSUserDefaults.standardUserDefaults setBool:NO forKey:@"screenBroadcastArmed"];
}
- (void)startRouteProbe {
    if(![self permitExplicitStart])return;NSUInteger generation=self.mediaStartGeneration;
    [self.vpn connectRouteProbe:^(BOOL ok){if(!ok||generation!=self.mediaStartGeneration||self.userDisconnected)return;
        [self prepareBroadcast];
        [self append:@"ROUTING EXPERIMENT ONLY: start the system screen broadcast so the local server stays available. No website pairing or YouTube needed. While parked, try the FULL URLs http://172.20.10.1:8080/local-route-probe and http://3.3.3.3:8080/local-route-probe in Tesla. A success page proves TCP reached this phone; failure does not identify browser policy by itself. Copy the test log and Route probe status. Disconnect VPN, then reconnect normally to remove the alias."];
    }];
}
- (void)routeProbeStatus { [self.vpn routeProbeStatus]; }
- (void)connectVPN {if([self permitExplicitStart])[self.vpn connect:nil];}
- (void)disconnectVPN { [self.vpn disconnect]; }
- (void)withVPN:(void (^)(void))ready {
    NSUInteger generation=self.mediaStartGeneration;
    if(2-self.discoveryMode.selectedSegmentIndex!=SLDiscoveryPhoneVPN || self.vpn.connected){ready();return;}
    [self.vpn connect:^(BOOL ok){if(ok&&generation==self.mediaStartGeneration&&!self.userDisconnected)ready();}];
}
- (void)start {if(![self permitExplicitStart])return; if(self.broadcastArmed){[self probeBroadcast];[self append:@"Screen broadcast mode is selected. Start it using the system broadcast button; Stop sharing exits this mode before starting the normal receiver."];return;} [self withVPN:^{[self startReceiver];}]; }
- (void)startReceiver {
    if(!self.receiver.isRunning)self.receiver.discoveryMode=2-self.discoveryMode.selectedSegmentIndex;
    if([self.receiver start]){[NSUserDefaults.standardUserDefaults setBool:YES forKey:@"receiverArmed"];UIApplication.sharedApplication.idleTimerDisabled=YES;[self links];
        [self startHealthWatch];
        // Build 105: stay awake in the background without PiP (location keep-alive, blue mark).
        Class awake=NSClassFromString(@"SLKeepAwake");if(awake){{__weak typeof(self) weakLog=self;[(id<SLKeepAwakeAPI>)awake setLog:^(NSString *line){dispatch_async(dispatch_get_main_queue(),^{[weakLog append:line];});}];}[(id<SLKeepAwakeAPI>)awake start];if(!self.keepAwakeLogged){self.keepAwakeLogged=YES;[self append:@"KEEP AWAKE ON: while sharing, ScreenLink uses location in the background (blue mark at the top of the iPhone) so iOS does not put it to sleep when there is no PiP window. If iOS asks, allow location While Using."];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,8*NSEC_PER_SEC),dispatch_get_main_queue(),^{NSString *problem=[(id<SLKeepAwakeAPI>)awake problem];if([problem isKindOfClass:NSString.class]&&problem.length)[self append:[@"KEEP AWAKE NOT ACTIVE: " stringByAppendingString:problem]];});}}
    }
}
- (void)stop {{Class awake=NSClassFromString(@"SLKeepAwake");if(awake)[(id<SLKeepAwakeAPI>)awake stop];self.keepAwakeLogged=NO;}[self stopHealthWatch];self.discoveryPolicyDenied=NO;[self.dashboard showPlayerState:@{}];self.youtubePiPRequested=NO;[self.youtubePiP reset];[self.youtubePiP removeFromSuperview];self.youtubePiP=nil;SLActivityFinish();self.mediaStartGeneration++;self.mediaOnlyRestarting=NO;[NSUserDefaults.standardUserDefaults setBool:NO forKey:@"resumeYouTubeOnReturn"]; [self stopBroadcast]; [NSUserDefaults.standardUserDefaults setBool:NO forKey:@"receiverArmed"];[self.session finish];[self endGrace];[self.receiver stop];[self.preview reset];[self.preview removeFromSuperview];self.preview=nil;if(_lastPixel){CVPixelBufferRelease(_lastPixel);_lastPixel=NULL;}UIApplication.sharedApplication.idleTimerDisabled=NO;[self append:@"Stopped. Video frames cleared."]; }
- (void)startMedia {
    if(![self permitExplicitStart])return;
    if(self.broadcastArmed){[self probeBroadcast];[self append:@"In screen broadcast mode, select ScreenLink VPN Phone inside YouTube AirPlay, then open Google Maps. The extension owns the receiver; no timed task or floating preview is needed for the main app. Verify both streams on your iPhone."];return;}
    [self withVPN:^{[self startMediaReady];}];
}
- (void)startMediaReady {
    [self startReceiver];if(!self.receiver.isRunning)return;
    self.session.allowWaitingForVideo=YES;[self.session start];
    [self append:@"NATIVE VIDEO TEST: open the fixed hotspot link on your Mac. Then switch to YouTube on iPhone, tap Cast → AirPlay & Bluetooth devices → ScreenLink VPN Phone. Do not start Control Center Screen Mirroring. Browser playback includes audio; press Play with sound on the Mac. A timed background session must be active before leaving ScreenLink. Native YouTube compatibility needs a device test."];
}
- (void)startSession {
    if(![self permitExplicitStart])return;
    self.session.allowWaitingForVideo=NO;
    if(!self.receiver.videoIsLive){[self append:@"The AirPlay video connection is not live yet. Reconnect ScreenLink VPN Phone in Screen Mirroring and wait for at least 10 fresh frames before starting the background test."];return;}
    [self.session start];
}
- (void)receivedPixel:(CVPixelBufferRef)pixel {
    if(self.userDisconnected||!self.receiver.isRunning)return;
    CVPixelBufferRetain(pixel);if(_lastPixel)CVPixelBufferRelease(_lastPixel);_lastPixel=pixel;
    [self.preview receivePixelBuffer:pixel];
}
- (void)startFloating {
    if(![self permitExplicitStart])return;
    if(!self.receiver.isRunning || !_lastPixel){[self append:@"Connect AirPlay first and wait for actual video received. Then return here and start floating preview."];return;}
    if(!self.preview){
        self.preview=[[FloatingPreview alloc]initWithFrame:CGRectZero];self.preview.translatesAutoresizingMaskIntoConstraints=NO;
        [self.previewSlot addSubview:self.preview];
        [NSLayoutConstraint activateConstraints:@[[self.preview.topAnchor constraintEqualToAnchor:self.previewSlot.topAnchor],[self.preview.bottomAnchor constraintEqualToAnchor:self.previewSlot.bottomAnchor],[self.preview.leadingAnchor constraintEqualToAnchor:self.previewSlot.leadingAnchor],[self.preview.trailingAnchor constraintEqualToAnchor:self.previewSlot.trailingAnchor]]];
        [self.previewSlot layoutIfNeeded];
        __weak Controller *weak=self;
        self.preview.status=^(NSString *message){[weak append:message];};
        self.preview.activityChanged=^(BOOL active){
            Controller *owner=weak;if(!owner)return;
            owner.receiver.compressedOnlyInBackground=!active;
            if(active)[owner endGrace];
            else if(!owner.session.active && UIApplication.sharedApplication.applicationState==UIApplicationStateBackground && owner.receiver.isRunning)[owner beginGrace];
        };
        [self.preview receivePixelBuffer:_lastPixel];
    }
    [self.preview startFloating];
}
// Build 71: one-time import of the website certificate from the user's own earlier
// ScreenLink IPA (or certificate + key files). It stays in the app for future builds.
- (void)importWebsiteCertificate {
    UIDocumentPickerViewController *picker=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:@[UTTypeItem] asCopy:YES];
    picker.allowsMultipleSelection=YES;picker.delegate=self;
    [self append:@"Pick your earlier ScreenLink IPA where https://car.tesla4khmer.com worked (or the certificate and private key files together)."];
    [self presentViewController:picker animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    BOOL saved=NO;NSString *message=[SLIdentityStore importFromURLs:urls success:&saved];
    for(NSURL *url in urls)[NSFileManager.defaultManager removeItemAtURL:url error:nil]; // picker copies only
    [self append:saved?message:[@"WEBSITE CERTIFICATE NOT SAVED: " stringByAppendingString:message]];
    if(saved){self.homeFailure=nil;if(self.receiver.isRunning)[self.receiver resumeListenersIfNeeded];[self updateHome];}
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:saved?@"Website certificate saved":@"Certificate not saved" message:saved?(self.receiver.isRunning?@"The website is starting now. Reload https://car.tesla4khmer.com/video in the car.":@"Tap Start. Then open https://car.tesla4khmer.com/video in the car."):message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];[self presentViewController:alert animated:YES completion:nil];
}
- (void)copyLog { UIPasteboard.generalPasteboard.string=self.text.text;[self append:@"Test log copied."]; }
// ---------- Build 150: trip timer ----------
// Times each step of the first start in the car, so the slow one can be fixed: app opened, car joined the
// Hotspot, car page connected, YouTube AirPlay connected, video handed over, first picture on the car.
// The result (TRIP TIMING) and the whole log are saved in phone storage, so closing the app does not lose them.
static double SLWall(void){return NSDate.date.timeIntervalSince1970;}
- (void)tripBegin:(NSString *)why {
 double now=SLWall();BOOL stale=!self.tripMarks||(self.tripDone&&now-self.tripLastActive>600)||(!self.tripDone&&now-self.tripStart>1800);
 if(!stale)return;self.tripStart=now;self.tripMarks=[NSMutableDictionary dictionary];self.tripDone=NO;
 [self append:[@"TRIP START: " stringByAppendingString:why]];
}
- (void)tripMark:(NSString *)name {
 double now=SLWall();self.tripLastActive=now;if(!self.tripMarks||self.tripDone||self.tripMarks[name])return;
 self.tripMarks[name]=@(MAX(0,now-self.tripStart));
 if(![name isEqual:@"picture"])return;
 self.tripDone=YES;NSArray *keys=@[@"app",@"car",@"page",@"airplay",@"video",@"picture"],*names=@[@"App open",@"Car joined",@"Car page",@"AirPlay",@"Video",@"Picture"];NSMutableArray *parts=[NSMutableArray array];
 for(NSUInteger i=0;i<keys.count;i++){NSNumber *t=self.tripMarks[keys[i]];if(t)[parts addObject:[NSString stringWithFormat:@"%@ %ld:%02ld",names[i],(long)t.doubleValue/60,(long)t.doubleValue%60]];}
 NSDateFormatter *f=[NSDateFormatter new];f.dateFormat=@"d MMM HH:mm";NSString *line=[NSString stringWithFormat:@"%@ · %@",[f stringFromDate:[NSDate dateWithTimeIntervalSince1970:self.tripStart]],[parts componentsJoinedByString:@" · "]];
 NSMutableArray *saved=[[NSUserDefaults.standardUserDefaults arrayForKey:@"tripTimings"]?:@[] mutableCopy];[saved insertObject:line atIndex:0];while(saved.count>3)[saved removeLastObject];[NSUserDefaults.standardUserDefaults setObject:saved forKey:@"tripTimings"];
 [self append:[@"TRIP TIMING: " stringByAppendingString:line]];
}
- (void)tripWatchLine:(NSString *)s {
 if([s hasPrefix:@"AirPlay control connection received"])[self tripMark:@"airplay"];
 else if([s hasPrefix:@"MEDIA PLAY REQUEST"])[self tripMark:@"video"];
 else if([s hasPrefix:@"CAR PLAYER: start took"])[self tripMark:@"picture"];
}
- (NSString *)savedLogPath {return [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES).firstObject stringByAppendingPathComponent:@"screenlink-log.txt"];}
- (void)saveLogLine:(NSString *)line {
 if(!self.savedLog){NSString *path=[self savedLogPath];if(![NSFileManager.defaultManager fileExistsAtPath:path])[NSFileManager.defaultManager createFileAtPath:path contents:nil attributes:nil];
  unsigned long long size=[[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil] fileSize];
  if(size>2*1024*1024){NSData *all=[NSData dataWithContentsOfFile:path];NSData *tail=[all subdataWithRange:NSMakeRange(all.length-1024*1024,1024*1024)];[tail writeToFile:path atomically:YES];}
  self.savedLog=[NSFileHandle fileHandleForWritingAtPath:path];[self.savedLog seekToEndOfFile];}
 @try{[self.savedLog writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];}@catch(NSException *e){self.savedLog=nil;}
}
- (void)copyTripLog {
 NSArray *saved=[NSUserDefaults.standardUserDefaults arrayForKey:@"tripTimings"]?:@[];
 NSData *all=[NSData dataWithContentsOfFile:[self savedLogPath]];if(all.length>600*1024)all=[all subdataWithRange:NSMakeRange(all.length-600*1024,600*1024)];
 NSString *log=all?[[NSString alloc]initWithData:all encoding:NSUTF8StringEncoding]?:@"":@"";
 UIPasteboard.generalPasteboard.string=[NSString stringWithFormat:@"TRIP TIMINGS (newest first):\n%@\n\nSAVED LOG (kept even if the app was closed):\n%@",saved.count?[saved componentsJoinedByString:@"\n"]:@"(no finished trip yet)",log];
 [self append:@"Trip log copied (timings of the last 3 trips + saved log)."];
}
- (NSArray<NSDictionary *> *)addresses {
    struct ifaddrs *head=NULL;if(getifaddrs(&head)!=0)return @[];
    NSMutableArray *result=[NSMutableArray array];
    for(struct ifaddrs *p=head;p;p=p->ifa_next) {
        if(!p->ifa_addr || p->ifa_addr->sa_family!=AF_INET)continue;
        NSString *name=[NSString stringWithUTF8String:p->ifa_name];if(![name hasPrefix:@"en"] && ![name hasPrefix:@"bridge"])continue;
        char address[INET_ADDRSTRLEN];struct sockaddr_in *a=(void *)p->ifa_addr;
        if(inet_ntop(AF_INET,&a->sin_addr,address,sizeof address)) {
            NSString *host=[NSString stringWithUTF8String:address];
            NSInteger priority=[name hasPrefix:@"bridge"]?0:([host hasPrefix:@"169.254."]?2:1);
            [result addObject:@{@"name":name,@"host":host,@"priority":@(priority)}];
        }
    }freeifaddrs(head);
    [result sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"priority"] compare:b[@"priority"]];}];return result;
}
- (NSString *)linkForAddress:(NSDictionary *)address {
    if([address[@"name"] hasPrefix:@"bridge"])return [NSString stringWithFormat:@"http://%@:8080/%@",address[@"host"],self.broadcastArmed?@"split":@""];
    return [NSString stringWithFormat:@"http://%@:8080/%@?token=%@",address[@"host"],self.broadcastArmed?@"split":@"",self.broadcastArmed?(self.broadcastToken?:@""):self.receiver.token];
}
- (void)copyViewer {
    if(!self.receiver.isRunning&&!self.broadcastArmed){[self append:@"Start the receiver first, then copy its active viewer link."];return;}
    NSDictionary *address=[self addresses].firstObject;
    if(!address){[self append:@"No Wi-Fi/hotspot address yet. Connect the viewer to your hotspot, then try again."];return;}
    NSString *link=[self linkForAddress:address];UIPasteboard.generalPasteboard.string=link;
    [self append:[NSString stringWithFormat:@"Viewer link copied (%@). Paste on the viewer device before casting.\n%@",address[@"name"],link]];
}
- (void)links {
    NSArray *addresses=[self addresses];
    for(NSDictionary *address in addresses)if([address[@"name"] hasPrefix:@"bridge"]){self.bookmark.text=[NSString stringWithFormat:@"Bookmark on your Mac:\n%@",[self linkForAddress:address]];break;}
    for(NSDictionary *address in addresses)[self append:[NSString stringWithFormat:@"Browser link (%@):\n%@",address[@"name"],[self linkForAddress:address]]];
    if(!addresses.count)[self append:@"No Wi-Fi/hotspot IPv4 address found. Connect the viewer, then show links again."];
}
- (void)beginGrace {
    if(self.backgroundTask!=UIBackgroundTaskInvalid || !self.receiver.isRunning)return;
    self.backgroundTask=[UIApplication.sharedApplication beginBackgroundTaskWithName:@"Finish AirPlay transition" expirationHandler:^{
        if(self.preview.active || self.youtubePiP.active || self.session.active){[self append:@"Transition time ended; PiP or background session is active. Continuing the receiver."];[self endGrace];return;}
        [self endGrace];[self append:@"PiP is inactive and background grace expired. Receiver remains armed, but iOS may suspend it. Return to ScreenLink to resume listening; a VPN alone does not grant background execution."];
    }];
}
- (void)endGrace {
    if(self.backgroundTask!=UIBackgroundTaskInvalid){[UIApplication.sharedApplication endBackgroundTask:self.backgroundTask];self.backgroundTask=UIBackgroundTaskInvalid;}
}
- (void)background {
    self.networkProbe.delegate=nil;[self.networkProbe stop];self.networkProbe=nil;
    if(self.broadcastArmed){[self append:@"Main app backgrounded in screen broadcast mode. The broadcast extension owns the streams while iOS keeps the user-started screen broadcast active."];[self endGrace];return;}
    if(self.youtubePiPRequested&&!self.youtubePiP.active)[self append:@"PIP NOT ACTIVE: the saved PiP request is not a running floating window. Return to ScreenLink and wait for YOUTUBE PiP ACTIVE; a temporary background task can expire early."];
    if(self.session.active){[self append:@"App backgrounded with a timed session active. Verify the H.264 viewer keeps updating without PiP."];[self endGrace];}
    else if(self.preview.active||self.youtubePiP.active){[self append:@"App backgrounded with floating preview active. Test whether the viewer keeps updating."];[self endGrace];}
    else {[self append:self.youtubePiPRequested?@"PIP NOT ACTIVE: return to ScreenLink and wait for YOUTUBE PiP ACTIVE before switching apps. The saved request alone cannot keep the receiver running.":@"Floating preview is not active. Only a short background grace is available. Return and start floating preview before switching apps."];[self beginGrace];}
}
- (void)active {
    // Build 178: "Start when ScreenLink opens" (also used by an iPhone Shortcut that opens ScreenLink in the car).
    if(!self.autoStartDone&&[NSUserDefaults.standardUserDefaults boolForKey:@"autoStartOnOpen"]&&!self.disconnectFlow.running&&!self.receiver.isRunning){self.autoStartDone=YES;[self append:@"AUTO START: ScreenLink opened, starting by itself."];dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.6*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[self startHome];});return;}
    self.autoStartDone=YES;
    [self updateHome];if(self.userDisconnected||self.disconnectFlow.running)return;
    [self requestLocalNetwork];
    if(![NSUserDefaults.standardUserDefaults boolForKey:@"widgetChecked51"]){[NSUserDefaults.standardUserDefaults setBool:YES forKey:@"widgetChecked51"];[self widgetDiagnostics];}
    if([NSUserDefaults.standardUserDefaults boolForKey:@"resumeYouTubeOnReturn"]){[self resumeYouTubeOnReturn];return;}
    [self prepareYouTubePiP];
    if(self.broadcastArmed){[self probeBroadcast];return;}
    if([NSUserDefaults.standardUserDefaults boolForKey:@"receiverArmed"] && !self.receiver.isRunning)[self start];
}
- (void)foreground {
    self.autoStartDone=NO;
    [self tripBegin:@"ScreenLink opened"];[self tripMark:@"app"];[self endGrace];[self append:@"App returned to foreground."];
}
@end
@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic,strong) UIWindow *window;
@property(nonatomic) SLWidgetRoute pendingWidgetAction;
@property(nonatomic) NSUInteger widgetGeneration;
- (void)consumeWidgetStart;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)options {
 SLWidgetRoute launchAction=SLRouteForURL(options[UIApplicationLaunchOptionsURLKey]);
 if(launchAction==SLWidgetRouteDisconnect){[NSUserDefaults.standardUserDefaults setBool:YES forKey:@"manualDisconnected"];[NSUserDefaults.standardUserDefaults setBool:NO forKey:@"receiverArmed"];[NSUserDefaults.standardUserDefaults setBool:NO forKey:@"resumeYouTubeOnReturn"];}
 // Build 165: the iPhone Duo version has a scene list in its Info.plist; its window is made by SLSceneDelegate.
 if([NSBundle.mainBundle objectForInfoDictionaryKey:@"UIApplicationSceneManifest"]){self.pendingWidgetAction=launchAction;return YES;}
 self.window=[[UIWindow alloc]initWithFrame:UIScreen.mainScreen.bounds];self.window.rootViewController=[Controller new];[self.window makeKeyAndVisible];self.pendingWidgetAction=launchAction;return YES;
}
- (void)cancelPendingWidgetAction {self.widgetGeneration++;self.pendingWidgetAction=SLWidgetRouteNone;}
- (BOOL)application:(UIApplication *)app openURL:(NSURL *)url options:(NSDictionary<UIApplicationOpenURLOptionsKey,id> *)options {
 SLWidgetRoute action=SLRouteForURL(url);if(action==SLWidgetRouteNone)return NO;
 self.widgetGeneration++;self.pendingWidgetAction=action;
 if(action==SLWidgetRouteDisconnect){self.pendingWidgetAction=SLWidgetRouteNone;[(Controller *)self.window.rootViewController disconnectAll];return YES;}
 if(app.applicationState==UIApplicationStateActive)[self consumeWidgetStart];return YES;
}
- (void)applicationDidBecomeActive:(UIApplication *)application {[self consumeWidgetStart];}
- (void)consumeWidgetStart {
 if(self.pendingWidgetAction==SLWidgetRouteNone)return;
 Controller *owner=(Controller *)self.window.rootViewController;[owner loadViewIfNeeded];[owner showHome];
 if(owner.disconnectFlow.running&&self.pendingWidgetAction==SLWidgetRouteStart){
  NSUInteger generation=self.widgetGeneration;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.25*NSEC_PER_SEC)),dispatch_get_main_queue(),^{if(generation==self.widgetGeneration)[self consumeWidgetStart];});return;
 }
 SLWidgetRoute action=self.pendingWidgetAction;self.pendingWidgetAction=SLWidgetRouteNone;
 if(action==SLWidgetRouteDisconnect)[owner disconnectAll];
 else if(action==SLWidgetRouteStart)[owner startFromWidget];
 else if(action==SLWidgetRouteResume)[owner resumeYouTubeOnReturn];
}
@end
// Build 165: iPhone Duo version. Same app, but iOS gives it a window through a scene, which apps built for
// iOS 27 must use. Opening links from the widgets and the app becoming active go through the app delegate as before.
@interface SLSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic,strong) UIWindow *window;
@end
@implementation SLSceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
 if(![scene isKindOfClass:UIWindowScene.class])return;
 AppDelegate *app=(AppDelegate *)UIApplication.sharedApplication.delegate;
 UIWindow *window=[[UIWindow alloc]initWithWindowScene:(UIWindowScene *)scene];
 window.rootViewController=app.window.rootViewController?:[Controller new];
 self.window=window;app.window=window;[window makeKeyAndVisible];
 for(UIOpenURLContext *link in options.URLContexts){SLWidgetRoute action=SLRouteForURL(link.URL);if(action!=SLWidgetRouteNone)app.pendingWidgetAction=action;}
}
- (void)scene:(UIScene *)scene openURLContexts:(NSSet<UIOpenURLContext *> *)contexts {
 AppDelegate *app=(AppDelegate *)UIApplication.sharedApplication.delegate;
 for(UIOpenURLContext *link in contexts)[app application:UIApplication.sharedApplication openURL:link.URL options:@{}];
}
- (void)sceneDidBecomeActive:(UIScene *)scene {[(AppDelegate *)UIApplication.sharedApplication.delegate consumeWidgetStart];}
@end
int main(int argc,char **argv){@autoreleasepool{
 return UIApplicationMain(argc,argv,nil,NSStringFromClass(AppDelegate.class));}}

