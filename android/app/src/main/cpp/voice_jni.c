#include <jni.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include "tinyasr.h"
#include "tinylid.h"

#define MAX_PCM (30 * 16000)
#define MAX_JSON (256 * 1024)

static void fail(JNIEnv *env, const char *message) {
    if ((*env)->ExceptionCheck(env)) return;
    jclass cls = (*env)->FindClass(env, "java/lang/IllegalStateException");
    if (cls) (*env)->ThrowNew(env, cls, message);
}

static float *audio(JNIEnv *env, jshortArray pcm, jint count) {
    if (!pcm || count < 1600 || count > MAX_PCM ||
        count > (*env)->GetArrayLength(env, pcm)) return NULL;
    float *out = malloc((size_t)count * sizeof(float));
    if (!out) return NULL;
    jshort buf[4096];
    for (jint offset = 0; offset < count;) {
        jint n = count - offset > 4096 ? 4096 : count - offset;
        (*env)->GetShortArrayRegion(env, pcm, offset, n, buf);
        if ((*env)->ExceptionCheck(env)) { free(out); return NULL; }
        for (jint i = 0; i < n; ++i) out[offset + i] = buf[i] / 32768.0f;
        offset += n;
    }
    memset(buf, 0, sizeof(buf));
    return out;
}

JNIEXPORT jint JNICALL
Java_com_vikneshraj_vikneshrajd_VoiceNative_version(JNIEnv *env, jclass cls) {
    (void)env; (void)cls;
    return (jint)tinyasr_version();
}

/* Consume the documented UTF-8 JSON arrays before the next upstream call.
 * Do not pass Tamil through JNI modified UTF-8. */
static int drain(tinyasr_file *file, char *json, size_t *used) {
    const char *part;
    while ((part = tinyasr_file_next(file)) != NULL) {
        size_t n = strlen(part);
        if (!n || n >= MAX_JSON - *used - 3) return 0;
        if (*used > 1) json[(*used)++] = ',';
        memcpy(json + *used, part, n);
        *used += n;
    }
    return 1;
}

JNIEXPORT jbyteArray JNICALL
Java_com_vikneshraj_vikneshrajd_VoiceNative_recognize(
    JNIEnv *env, jclass cls, jstring model, jstring vad, jstring language,
    jshortArray pcm, jint count) {
    (void)cls;
    float *samples = NULL;
    const char *mp = NULL, *vp = NULL, *lang = NULL;
    tinyasr_models *models = NULL;
    tinyasr_file *file = NULL;
    char *json = NULL;
    jbyteArray result = NULL;
    size_t used = 1;
    char err[512] = {0};

    if (!model || !vad || !language) goto done;
    samples = audio(env, pcm, count);
    if (!samples) goto done;
    mp = (*env)->GetStringUTFChars(env, model, NULL);
    if (!mp) goto done;
    vp = (*env)->GetStringUTFChars(env, vad, NULL);
    if (!vp) goto done;
    lang = (*env)->GetStringUTFChars(env, language, NULL);
    if (!lang || (strcmp(lang, "en") && strcmp(lang, "ta"))) goto done;
    models = tinyasr_load_file(mp, vp, err, sizeof(err));
    if (!models) goto done;
    tinyasr_set_threads(models, 2);
    file = tinyasr_file_new(models, lang, 4, err, sizeof(err));
    if (!file) goto done;
    json = malloc(MAX_JSON);
    if (!json) goto done;
    json[0] = '[';
    for (jint offset = 0; offset < count;) {
        jint n = count - offset > 8000 ? 8000 : count - offset;
        tinyasr_file_push(file, samples + offset, (size_t)n);
        if (!drain(file, json, &used)) goto done;
        offset += n;
    }
    tinyasr_file_finish(file);
    if (!drain(file, json, &used)) goto done;
    json[used++] = ']';
    result = (*env)->NewByteArray(env, (jsize)used);
    if (result) (*env)->SetByteArrayRegion(env, result, 0, (jsize)used, (const jbyte *)json);
done:
    if (file) tinyasr_file_free(file);
    if (models) tinyasr_free(models);
    if (json) { memset(json, 0, MAX_JSON); free(json); }
    if (samples) { memset(samples, 0, (size_t)count * sizeof(float)); free(samples); }
    if (lang) (*env)->ReleaseStringUTFChars(env, language, lang);
    if (vp) (*env)->ReleaseStringUTFChars(env, vad, vp);
    if (mp) (*env)->ReleaseStringUTFChars(env, model, mp);
    if (!result) fail(env, "TinyASR could not transcribe the recording.");
    return result;
}

JNIEXPORT jstring JNICALL
Java_com_vikneshraj_vikneshrajd_VoiceNative_detect(
    JNIEnv *env, jclass cls, jbyteArray lid, jbyteArray vad,
    jshortArray pcm, jint count) {
    (void)cls;
    float *samples = NULL;
    jbyte *lb = NULL, *vb = NULL;
    TinylidModel *model = NULL;
    jstring result = NULL;
    char lang[32] = {0};
    float confidence = 0;
    if (!lid || !vad) goto done;
    jsize ln = (*env)->GetArrayLength(env, lid), vn = (*env)->GetArrayLength(env, vad);
    if (ln <= 0 || ln > 16*1024*1024 || vn <= 0 || vn > 8*1024*1024) goto done;
    samples = audio(env, pcm, count);
    if (!samples) goto done;
    lb = (*env)->GetByteArrayElements(env, lid, NULL);
    if (!lb) goto done;
    vb = (*env)->GetByteArrayElements(env, vad, NULL);
    if (!vb) goto done;
    model = tinylid_load((const uint8_t *)lb, (size_t)ln);
    if (!model || tinylid_set_vad(model, (const uint8_t *)vb, (size_t)vn) != 0) goto done;
    tinylid_set_threads(model, 2);
    int status = tinylid_detect(model, samples, (size_t)count, "en,ta",
                                lang, sizeof(lang), &confidence);
    if (status == 1 && isfinite(confidence) && confidence >= 0.65f &&
        (!strcmp(lang, "en") || !strcmp(lang, "ta"))) {
        result = (*env)->NewStringUTF(env, lang);
    } else if (status >= 0) {
        result = (*env)->NewStringUTF(env, "");
    }
done:
    if (model) tinylid_free(model);
    if (vb) (*env)->ReleaseByteArrayElements(env, vad, vb, JNI_ABORT);
    if (lb) (*env)->ReleaseByteArrayElements(env, lid, lb, JNI_ABORT);
    if (samples) { memset(samples, 0, (size_t)count * sizeof(float)); free(samples); }
    if (!result) fail(env, "TinyASR could not identify the language.");
    return result;
}
