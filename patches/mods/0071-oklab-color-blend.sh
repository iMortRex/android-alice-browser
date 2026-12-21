#!/bin/bash
# 通用 OKLab 颜色插值接口：供 0075、0074 及后续功能复用。

set -e

path1="ui/android/java/src/org/chromium/ui/util/ColorUtils.java"

# 检测是否已应用
if grep -q 'Alice patch start 0071' "$path1"; then
    exit 100
fi

if grep -q 'blendColorsOklab' "$path1"; then
    echo "ColorUtils.blendColorsOklab already exists" >&2
    exit 101
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

sed -i '$i\
    // Alice patch start 0071\
    /**\
     * Perceptual OKLab coordinates cached for repeated interpolation.\
     */\
    public static final class OklabColor {\
        private final @ColorInt int mColor;\
        private final double mL;\
        private final double mA;\
        private final double mB;\
\
        private OklabColor(@ColorInt int color, double l, double a, double b) {\
            mColor = color;\
            mL = l;\
            mA = a;\
            mB = b;\
        }\
    }\
\
    private static final double[] ALICE_SRGB_TO_LINEAR = createAliceSrgbToLinearTable();\
\
    private static double[] createAliceSrgbToLinearTable() {\
        double[] table = new double[256];\
        for (int channel = 0; channel < table.length; channel++) {\
            double value = channel / 255.0;\
            table[channel] =\
                    value <= 0.04045\
                            ? value / 12.92\
                            : Math.pow((value + 0.055) / 1.055, 2.4);\
        }\
        return table;\
    }\
\
    private static final float[] ALICE_LINEAR_TO_SRGB = createAliceLinearToSrgbTable();\
\
    private static float[] createAliceLinearToSrgbTable() {\
        float[] table = new float[4097];\
        for (int sample = 0; sample < table.length; sample++) {\
            double value = sample / 4096.0;\
            table[sample] =\
                    (float)\
                            (value <= 0.0031308\
                                    ? 12.92 * value\
                                    : 1.055 * Math.pow(value, 1.0 / 2.4) - 0.055);\
        }\
        return table;\
    }\
\
    /** Converts an sRGB color to OKLab once for animation endpoints. */\
    public static OklabColor createOklabColor(@ColorInt int color) {\
        double r = aliceSrgbToLinear(Color.red(color));\
        double g = aliceSrgbToLinear(Color.green(color));\
        double b = aliceSrgbToLinear(Color.blue(color));\
        double l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);\
        double m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);\
        double s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);\
        return new OklabColor(\
                color,\
                0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,\
                1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,\
                0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s);\
    }\
\
    /** Interpolates cached OKLab endpoints without repeating input conversion. */\
    public static @ColorInt int blendOklabColors(\
            OklabColor from,\
            OklabColor to,\
            @FloatRange(from = 0f, to = 1f) float fraction) {\
        if (fraction <= 0f) return from.mColor;\
        if (fraction >= 1f) return to.mColor;\
\
        double labL = from.mL + (to.mL - from.mL) * fraction;\
        double labA = from.mA + (to.mA - from.mA) * fraction;\
        double labB = from.mB + (to.mB - from.mB) * fraction;\
        double l = labL + 0.3963377774 * labA + 0.2158037573 * labB;\
        double m = labL - 0.1055613458 * labA - 0.0638541728 * labB;\
        double s = labL - 0.0894841775 * labA - 1.291485548 * labB;\
        l = l * l * l;\
        m = m * m * m;\
        s = s * s * s;\
\
        return Color.argb(\
                255,\
                aliceLinearToSrgb(\
                        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),\
                aliceLinearToSrgb(\
                        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),\
                aliceLinearToSrgb(\
                        -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s));\
    }\
\
    /**\
     * Interpolates opaque colors in OKLab for a more even perceptual transition.\
     *\
     * <p>Translucent colors fall back to the existing premultiplied sRGB interpolation.\
     *\
     * @param from Color at fraction zero.\
     * @param to Color at fraction one.\
     * @param fraction Interpolation fraction from zero to one.\
     * @return Interpolated opaque sRGB color.\
     */\
    public static @ColorInt int blendColorsOklab(\
            @ColorInt int from, @ColorInt int to, @FloatRange(from = 0f, to = 1f) float fraction) {\
        if (fraction <= 0f) return from;\
        if (fraction >= 1f) return to;\
        if (Color.alpha(from) != 255 || Color.alpha(to) != 255) {\
            return blendColorsMultiply(from, to, fraction);\
        }\
\
        double fromR = aliceSrgbToLinear(Color.red(from));\
        double fromG = aliceSrgbToLinear(Color.green(from));\
        double fromB = aliceSrgbToLinear(Color.blue(from));\
        double fromL = Math.cbrt(\
                0.4122214708 * fromR + 0.5363325363 * fromG + 0.0514459929 * fromB);\
        double fromM = Math.cbrt(\
                0.2119034982 * fromR + 0.6806995451 * fromG + 0.1073969566 * fromB);\
        double fromS = Math.cbrt(\
                0.0883024619 * fromR + 0.2817188376 * fromG + 0.6299787005 * fromB);\
\
        double toR = aliceSrgbToLinear(Color.red(to));\
        double toG = aliceSrgbToLinear(Color.green(to));\
        double toB = aliceSrgbToLinear(Color.blue(to));\
        double toL = Math.cbrt(\
                0.4122214708 * toR + 0.5363325363 * toG + 0.0514459929 * toB);\
        double toM = Math.cbrt(\
                0.2119034982 * toR + 0.6806995451 * toG + 0.1073969566 * toB);\
        double toS = Math.cbrt(\
                0.0883024619 * toR + 0.2817188376 * toG + 0.6299787005 * toB);\
\
        double fromLabL = 0.2104542553 * fromL + 0.793617785 * fromM - 0.0040720468 * fromS;\
        double fromLabA = 1.9779984951 * fromL - 2.428592205 * fromM + 0.4505937099 * fromS;\
        double fromLabB = 0.0259040371 * fromL + 0.7827717662 * fromM - 0.808675766 * fromS;\
        double toLabL = 0.2104542553 * toL + 0.793617785 * toM - 0.0040720468 * toS;\
        double toLabA = 1.9779984951 * toL - 2.428592205 * toM + 0.4505937099 * toS;\
        double toLabB = 0.0259040371 * toL + 0.7827717662 * toM - 0.808675766 * toS;\
\
        double labL = fromLabL + (toLabL - fromLabL) * fraction;\
        double labA = fromLabA + (toLabA - fromLabA) * fraction;\
        double labB = fromLabB + (toLabB - fromLabB) * fraction;\
        double l = labL + 0.3963377774 * labA + 0.2158037573 * labB;\
        double m = labL - 0.1055613458 * labA - 0.0638541728 * labB;\
        double s = labL - 0.0894841775 * labA - 1.291485548 * labB;\
        l = l * l * l;\
        m = m * m * m;\
        s = s * s * s;\
\
        int red = aliceLinearToSrgb(\
                4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s);\
        int green = aliceLinearToSrgb(\
                -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s);\
        int blue = aliceLinearToSrgb(\
                -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s);\
        return Color.argb(255, red, green, blue);\
    }\
\
    private static double aliceSrgbToLinear(int channel) {\
        return ALICE_SRGB_TO_LINEAR[channel];\
    }\
\
    private static int aliceLinearToSrgb(double value) {\
        if (value <= 0.0) return 0;\
        if (value >= 1.0) return 255;\
        double scaled = value * 4096.0;\
        int lower = (int) scaled;\
        int upper = Math.min(lower + 1, 4096);\
        float fraction = (float) (scaled - lower);\
        float encoded =\
                ALICE_LINEAR_TO_SRGB[lower]\
                        + (ALICE_LINEAR_TO_SRGB[upper] - ALICE_LINEAR_TO_SRGB[lower])\
                                * fraction;\
        return Math.round(encoded * 255.0f);\
    }\
    // Alice patch end 0071' "$path1"
