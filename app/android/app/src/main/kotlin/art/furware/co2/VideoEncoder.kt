package art.furware.co2

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer

/** 把一串 PNG 帧编码成 H.264 MP4（无音轨）。 */
object VideoEncoder {
    fun encode(paths: List<String>, fps: Int, width: Int, height: Int, output: String): String {
        val w = width and 0xFFFFFFFE.toInt()
        val h = height and 0xFFFFFFFE.toInt()
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, w, h).apply {
            setInteger(
                MediaFormat.KEY_COLOR_FORMAT,
                MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible
            )
            setInteger(MediaFormat.KEY_BIT_RATE, maxOf(2_000_000, w * h * fps / 3))
            setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }
        val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        codec.start()
        val muxer = MediaMuxer(output, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var trackIndex = -1
        var muxerStarted = false
        val info = MediaCodec.BufferInfo()

        fun drain(end: Boolean) {
            while (true) {
                val index = codec.dequeueOutputBuffer(info, if (end) 10_000 else 0)
                when {
                    index == MediaCodec.INFO_TRY_AGAIN_LATER -> if (!end) return
                    index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        trackIndex = muxer.addTrack(codec.outputFormat)
                        muxer.start()
                        muxerStarted = true
                    }
                    index >= 0 -> {
                        val buffer = codec.getOutputBuffer(index)!!
                        if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) {
                            info.size = 0
                        }
                        if (info.size > 0 && muxerStarted) {
                            buffer.position(info.offset)
                            buffer.limit(info.offset + info.size)
                            muxer.writeSampleData(trackIndex, buffer, info)
                        }
                        codec.releaseOutputBuffer(index, false)
                        if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
                    }
                }
            }
        }

        val pixels = IntArray(w * h)
        for ((frame, path) in paths.withIndex()) {
            val bitmap = BitmapFactory.decodeFile(path) ?: continue
            val scaled = if (bitmap.width == w && bitmap.height == h) {
                bitmap
            } else {
                Bitmap.createScaledBitmap(bitmap, w, h, true)
            }
            scaled.getPixels(pixels, 0, w, 0, 0, w, h)
            if (scaled !== bitmap) bitmap.recycle()
            scaled.recycle()

            val index = codec.dequeueInputBuffer(100_000)
            if (index < 0) continue
            val image = codec.getInputImage(index) ?: continue
            fillYuv(image, pixels, w, h)
            val pts = frame.toLong() * 1_000_000L / fps
            codec.queueInputBuffer(index, 0, 0, pts, 0)
            drain(false)
        }
        val eos = codec.dequeueInputBuffer(100_000)
        if (eos >= 0) {
            codec.queueInputBuffer(
                eos, 0, 0,
                paths.size.toLong() * 1_000_000L / fps,
                MediaCodec.BUFFER_FLAG_END_OF_STREAM
            )
        }
        drain(true)
        codec.stop()
        codec.release()
        if (muxerStarted) muxer.stop()
        muxer.release()
        return output
    }

    private fun fillYuv(image: android.media.Image, pixels: IntArray, w: Int, h: Int) {
        val yPlane = image.planes[0]
        val uPlane = image.planes[1]
        val vPlane = image.planes[2]
        val yBuffer = yPlane.buffer
        val uBuffer = uPlane.buffer
        val vBuffer = vPlane.buffer

        for (y in 0 until h) {
            val yRow = y * yPlane.rowStride
            for (x in 0 until w) {
                val c = pixels[y * w + x]
                val r = (c shr 16) and 0xFF
                val g = (c shr 8) and 0xFF
                val b = c and 0xFF
                val yy = ((66 * r + 129 * g + 25 * b + 128) shr 8) + 16
                yBuffer.put(yRow + x * yPlane.pixelStride, yy.coerceIn(0, 255).toByte())
            }
        }

        val halfW = w / 2
        val halfH = h / 2
        val uRowStride = uPlane.rowStride
        val vRowStride = vPlane.rowStride
        for (y in 0 until halfH) {
            val uRow = y * uRowStride
            val vRow = y * vRowStride
            for (x in 0 until halfW) {
                val c = pixels[(y * 2) * w + x * 2]
                val r = (c shr 16) and 0xFF
                val g = (c shr 8) and 0xFF
                val b = c and 0xFF
                val uu = ((-38 * r - 74 * g + 112 * b + 128) shr 8) + 128
                val vv = ((112 * r - 94 * g - 18 * b + 128) shr 8) + 128
                uBuffer.put(uRow + x * uPlane.pixelStride, uu.coerceIn(0, 255).toByte())
                vBuffer.put(vRow + x * vPlane.pixelStride, vv.coerceIn(0, 255).toByte())
            }
        }
    }
}
