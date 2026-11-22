package art.furware.co2

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "co2/video"
        ).setMethodCallHandler { call, result ->
            if (call.method != "encodeVideo") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val paths = call.argument<List<String>>("paths")
            val fps = call.argument<Int>("fps") ?: 24
            val width = call.argument<Int>("width") ?: 1080
            val height = call.argument<Int>("height") ?: 1920
            val output = call.argument<String>("output")
            if (paths == null || output == null) {
                result.error("video", "missing arguments", null)
                return@setMethodCallHandler
            }
            Thread {
                try {
                    VideoEncoder.encode(paths, fps, width, height, output)
                    runOnUiThread { result.success(output) }
                } catch (error: Exception) {
                    runOnUiThread {
                        result.error("video", error.message ?: "encode failed", null)
                    }
                }
            }.start()
        }
    }
}
