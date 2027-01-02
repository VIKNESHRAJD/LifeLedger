package com.vikneshraj.vikneshrajd;

/** The only native speech interface. No platform speech service or remote ASR. */
public final class VoiceNative {
    public static final boolean AVAILABLE;
    static {
        boolean ready;
        try {
            System.loadLibrary("lifeledger_voice");
            ready = version() == 10;
        } catch (LinkageError | SecurityException e) {
            ready = false;
        }
        AVAILABLE = ready;
    }

    private VoiceNative() {}
    private static native int version();
    public static native byte[] recognize(String model, String vad, String language,
                                           short[] pcm, int count);
    public static native String detect(byte[] lid, byte[] vad, short[] pcm, int count);
}
