#import "BlueToothModule.h"
#import "Tidora-Swift.h"

@implementation BlueToothModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(initBluetooth:callback:))
WX_EXPORT_METHOD_SYNC(@selector(bluetoothAuthorizationStatus))
WX_EXPORT_METHOD_SYNC(@selector(openBluetoothSetting))
WX_EXPORT_METHOD(@selector(startScanBluetooth:callback:))
WX_EXPORT_METHOD(@selector(stopScanBlueTooth))
WX_EXPORT_METHOD(@selector(startConnectPeripheral:callback:))
WX_EXPORT_METHOD_SYNC(@selector(cancelPeripheralConnection))
WX_EXPORT_METHOD_SYNC(@selector(isPeripheralConnected:))
WX_EXPORT_METHOD(@selector(sendData:callback:))
WX_EXPORT_METHOD(@selector(getPeripheralFucs:callback:))
WX_EXPORT_METHOD_SYNC(@selector(startShaking:))
WX_EXPORT_METHOD_SYNC(@selector(stopShaking))
WX_EXPORT_METHOD_SYNC(@selector(shakeUpdateParams:))
WX_EXPORT_METHOD_SYNC(@selector(getMusicList))
WX_EXPORT_METHOD_SYNC(@selector(setMusicPlayList:))
WX_EXPORT_METHOD(@selector(musicStartPlay:callback:))
WX_EXPORT_METHOD_SYNC(@selector(musicStop))
WX_EXPORT_METHOD_SYNC(@selector(musicPause))
WX_EXPORT_METHOD_SYNC(@selector(musicContinuePlay))
WX_EXPORT_METHOD_SYNC(@selector(musicPlayNext))
WX_EXPORT_METHOD_SYNC(@selector(musicPlayPre))
WX_EXPORT_METHOD_SYNC(@selector(musicSeek:))
WX_EXPORT_METHOD_SYNC(@selector(musicIsPlaying))
WX_EXPORT_METHOD_SYNC(@selector(musicUpdateParams:))
WX_EXPORT_METHOD_SYNC(@selector(startRecording:))
WX_EXPORT_METHOD_SYNC(@selector(stopRecording))
WX_EXPORT_METHOD_SYNC(@selector(recordingUpdateParams:))
WX_EXPORT_METHOD(@selector(startCustomPresetMode:callback:))
WX_EXPORT_METHOD_SYNC(@selector(stopCustomPresetMode))
WX_EXPORT_METHOD_SYNC(@selector(stopListModeWaves))
WX_EXPORT_METHOD(@selector(startGyro:callback:))
WX_EXPORT_METHOD_SYNC(@selector(stopGyro))

@end
