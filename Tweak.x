#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <Vision/Vision.h>
#import <notify.h>

static NSString *const kPrefsPath = @"/var/jb/var/mobile/Library/Preferences/com.terenceethan33.opticunlock.plist";
static NSString *const kFacePrintsPath = @"/var/jb/var/mobile/Library/Preferences/opticunlock_faceprints.plist";
static NSString *const kPrefsNotification = @"com.terenceethan33.opticunlock/ReloadPrefs";

static BOOL gEnabled = YES;
static BOOL gKeepTouchID = YES;

static void loadPreferences(void) {
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath];
    if (!prefs) return;
    gEnabled = prefs[@"enabled"] ? [prefs[@"enabled"] boolValue] : YES;
    gKeepTouchID = prefs[@"keepTouchID"] ? [prefs[@"keepTouchID"] boolValue] : YES;
}

@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
- (BOOL)isUILocked;
- (void)unlockUIFromSource:(int)source withOptions:(id)options;
@end

@interface OpticUnlockManager : NSObject <AVCaptureVideoDataOutputSampleBufferDelegate>
@property (nonatomic, strong) AVCaptureSession *captureSession;
@property (nonatomic, assign) BOOL isScanning;
@property (nonatomic, assign) BOOL sawEyesOpen;
@property (nonatomic, assign) BOOL sawBlink;
@property (nonatomic, assign) NSInteger failedAttempts;
+ (instancetype)sharedManager;
- (void)startScanning;
- (void)stopScanning;
@end

@implementation OpticUnlockManager

+ (instancetype)sharedManager {
    static OpticUnlockManager *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[self alloc] init];
    });
    return shared;
}

- (void)startScanning {
    if (!gEnabled || self.isScanning || self.failedAttempts >= 3) return;
    self.isScanning = YES;
    self.sawEyesOpen = NO;
    self.sawBlink = NO;

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
        if (!self.captureSession) {
            self.captureSession = [[AVCaptureSession alloc] init];
            self.captureSession.sessionPreset = AVCaptureSessionPresetMedium;

            AVCaptureDevice *frontCam = [AVCaptureDevice defaultDeviceWithDeviceType:AVCaptureDeviceTypeBuiltInWideAngleCamera
                                                                           mediaType:AVMediaTypeVideo
                                                                            position:AVCaptureDevicePositionFront];
            if (!frontCam) {
                self.isScanning = NO;
                return;
            }

            NSError *error = nil;
            AVCaptureDeviceInput *input = [AVCaptureDeviceInput deviceInputWithDevice:frontCam error:&error];
            if (input && [self.captureSession canAddInput:input]) {
                [self.captureSession addInput:input];
            }

            AVCaptureVideoDataOutput *output = [[AVCaptureVideoDataOutput alloc] init];
            output.alwaysDiscardsLateVideoFrames = YES;
            dispatch_queue_t videoQueue = dispatch_queue_create("com.terenceethan33.opticunlock.video", DISPATCH_QUEUE_SERIAL);
            [output setSampleBufferDelegate:self queue:videoQueue];

            if ([self.captureSession canAddOutput:output]) {
                [self.captureSession addOutput:output];
            }
        }

        if (!self.captureSession.isRunning) {
            [self.captureSession startRunning];
        }
    });
}

- (void)stopScanning {
    if (!self.isScanning) return;
    self.isScanning = NO;

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
        if (self.captureSession && self.captureSession.isRunning) {
            [self.captureSession stopRunning];
        }
    });
}

- (BOOL)isEyeClosedFromPoints:(VNFaceLandmarkRegion2D *)eye {
    if (!eye || eye.pointCount < 6) return NO;
    const CGPoint *pts = eye.normalizedPoints;
    CGFloat v1 = hypot(pts[1].x - pts[5].x, pts[1].y - pts[5].y);
    CGFloat v2 = hypot(pts[2].x - pts[4].x, pts[2].y - pts[4].y);
    CGFloat h  = hypot(pts[0].x - pts[3].x, pts[0].y - pts[3].y);
    if (h == 0) return NO;
    CGFloat ear = (v1 + v2) / (2.0 * h);
    return (ear < 0.18);
}

- (BOOL)matchesEnrolledFace:(CVPixelBufferRef)pixelBuffer {
    NSDictionary *prints = [NSDictionary dictionaryWithContentsOfFile:kFacePrintsPath];
    if (prints.count == 0) return NO;

    VNGenerateImageFeaturePrintRequest *req = [[VNGenerateImageFeaturePrintRequest alloc] init];
    VNImageRequestHandler *handler = [[VNImageRequestHandler alloc] initWithCVPixelBuffer:pixelBuffer options:@{}];
    if (![handler performRequests:@[req] error:nil] || req.results.count == 0) return NO;

    VNFeaturePrintObservation *livePrint = req.results.firstObject;
    float bestDistance = 999.0f;

    for (NSData *data in prints.allValues) {
        VNFeaturePrintObservation *saved = [NSKeyedUnarchiver unarchivedObjectOfClass:[VNFeaturePrintObservation class]
                                                                             fromData:data
                                                                                error:nil];
        if (!saved) continue;
        float distance = 0;
        if ([livePrint computeDistance:&distance toFeaturePrintObservation:saved error:nil]) {
            if (distance < bestDistance) bestDistance = distance;
        }
    }
    return (bestDistance < 0.50f);
}

- (void)captureOutput:(AVCaptureOutput *)output
didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer
       fromConnection:(AVCaptureConnection *)connection {
    if (!self.isScanning) return;

    SBLockScreenManager *lsManager = [%c(SBLockScreenManager) sharedInstance];
    if (lsManager && ![lsManager isUILocked]) {
        [self stopScanning];
        return;
    }

    CVPixelBufferRef pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer);
    if (!pixelBuffer) return;

    VNDetectFaceLandmarksRequest *landmarkReq = [[VNDetectFaceLandmarksRequest alloc] initWithCompletionHandler:^(VNRequest *request, NSError *error) {
        if (error || request.results.count == 0) return;

        VNFaceObservation *face = request.results.firstObject;
        BOOL leftClosed = [self isEyeClosedFromPoints:face.landmarks.leftEye];
        BOOL rightClosed = [self isEyeClosedFromPoints:face.landmarks.rightEye];

        if (!leftClosed && !rightClosed) {
            self.sawEyesOpen = YES;
        } else if (self.sawEyesOpen && (leftClosed || rightClosed)) {
            self.sawBlink = YES;
        }

        if (self.sawBlink && [self matchesEnrolledFace:pixelBuffer]) {
            self.failedAttempts = 0;
            [self stopScanning];
            dispatch_async(dispatch_get_main_queue(), ^{
                SBLockScreenManager *mgr = [%c(SBLockScreenManager) sharedInstance];
                if (mgr && [mgr isUILocked]) {
                    [mgr unlockUIFromSource:0 withOptions:nil];
                }
            });
        }
    }];

    VNImageRequestHandler *handler = [[VNImageRequestHandler alloc] initWithCVPixelBuffer:pixelBuffer options:@{}];
    [handler performRequests:@[landmarkReq] error:nil];
}

@end

%group SpringBoardHooks

%hook SBLockScreenManager

- (void)_finishUIUnlockFromSource:(int)source withOptions:(id)options {
    [OpticUnlockManager sharedManager].failedAttempts = 0;
    [[OpticUnlockManager sharedManager] stopScanning];
    %orig;
}

- (void)lockUIFromSource:(int)source withOptions:(id)options {
    %orig;
    [[OpticUnlockManager sharedManager] stopScanning];
}

%end

%hook SpringBoard

- (void)_backlightWillTurnOnForReason:(long long)reason {
    %orig;
    SBLockScreenManager *lsManager = [%c(SBLockScreenManager) sharedInstance];
    if (lsManager && [lsManager isUILocked]) {
        [[OpticUnlockManager sharedManager] startScanning];
    }
}

%end

%end

%ctor {
    loadPreferences();
    int token = 0;
    notify_register_dispatch(kPrefsNotification.UTF8String, &token, dispatch_get_main_queue(), ^(int t) {
        loadPreferences();
    });

    if (NSClassFromString(@"SBLockScreenManager")) {
        %init(SpringBoardHooks);
    }
}
