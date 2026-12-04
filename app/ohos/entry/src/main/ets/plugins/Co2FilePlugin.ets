import {
  FlutterPlugin,
  FlutterPluginBinding,
  MethodCall,
  MethodCallHandler,
  MethodChannel,
  MethodResult,
} from '@ohos/flutter_ohos';
import picker from '@ohos.file.picker';
import fs from '@ohos.file.fs';
import util from '@ohos.util';

export default class Co2FilePlugin implements FlutterPlugin, MethodCallHandler {
  private channel: MethodChannel | null = null;
  private context: Context | null = null;

  getUniqueClassName(): string {
    return 'Co2FilePlugin';
  }

  onAttachedToEngine(binding: FlutterPluginBinding): void {
    this.context = binding.getApplicationContext();
    this.channel = new MethodChannel(binding.getBinaryMessenger(), 'co2/files');
    this.channel.setMethodCallHandler(this);
  }

  onDetachedFromEngine(binding: FlutterPluginBinding): void {
    this.channel?.setMethodCallHandler(null);
    this.channel = null;
    this.context = null;
  }

  async onMethodCall(call: MethodCall, result: MethodResult): Promise<void> {
    try {
      const context = this.context;
      if (context === null) {
        result.error('co2_files', 'no context', null);
        return;
      }
      if (call.method === 'pick') {
        const viewPicker = new picker.DocumentViewPicker(context);
        const options = new picker.DocumentSelectOptions();
        options.maxSelectNumber = 1;
        const uris = await viewPicker.select(options);
        if (uris == null || uris.length === 0) {
          result.success(null);
          return;
        }
        const file = fs.openSync(uris[0], fs.OpenMode.READ_ONLY);
        const stat = fs.statSync(file.fd);
        const buffer = new ArrayBuffer(stat.size);
        fs.readSync(file.fd, buffer);
        fs.closeSync(file);
        const base64 = new util.Base64Helper().encodeToStringSync(new Uint8Array(buffer));
        result.success(base64);
        return;
      }
      if (call.method === 'save') {
        const name = call.argument('name') as string;
        const data = call.argument('data') as string;
        const viewPicker = new picker.DocumentViewPicker(context);
        const options = new picker.DocumentSaveOptions();
        options.newFileNames = [name];
        const uris = await viewPicker.save(options);
        if (uris == null || uris.length === 0) {
          result.success(null);
          return;
        }
        const bytes = new util.Base64Helper().decodeSync(data);
        const file = fs.openSync(
          uris[0],
          fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC,
        );
        fs.writeSync(file.fd, bytes.buffer);
        fs.closeSync(file);
        result.success(uris[0]);
        return;
      }
      result.notImplemented();
    } catch (error) {
      result.error('co2_files', '' + error, null);
    }
  }
}
