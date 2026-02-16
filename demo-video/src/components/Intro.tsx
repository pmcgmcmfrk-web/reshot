import React from "react";
import {
  AbsoluteFill,
  useCurrentFrame,
  useVideoConfig,
  interpolate,
  spring,
} from "remotion";

export const Intro: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // Phase 1: "You screenshot 50 things a week" (frames 0-90)
  const text1Opacity = interpolate(frame, [0, 15, 75, 90], [0, 1, 1, 0], {
    extrapolateRight: "clamp",
    extrapolateLeft: "clamp",
  });
  const text1Y = interpolate(frame, [0, 15], [20, 0], {
    extrapolateRight: "clamp",
  });

  // Phase 2: "They sit forgotten. Dead data." (frames 80-170)
  const text2Opacity = interpolate(
    frame,
    [80, 95, 155, 170],
    [0, 1, 1, 0],
    { extrapolateRight: "clamp", extrapolateLeft: "clamp" }
  );
  const text2Y = interpolate(frame, [80, 95], [20, 0], {
    extrapolateRight: "clamp",
  });

  // Phase 3: "What if they came alive?" (frames 160-250)
  const text3Opacity = interpolate(
    frame,
    [160, 175, 235, 250],
    [0, 1, 1, 0],
    { extrapolateRight: "clamp", extrapolateLeft: "clamp" }
  );

  // Phase 4: Logo reveal (frames 240+)
  const logoSpring = spring({
    frame: frame - 250,
    fps,
    config: { damping: 12, mass: 0.6 },
    durationInFrames: 30,
  });

  const taglineSpring = spring({
    frame: frame - 280,
    fps,
    config: { damping: 12, mass: 0.6 },
    durationInFrames: 30,
  });

  // Accent: "Powered entirely by Claude"
  const poweredOpacity = interpolate(frame, [310, 340], [0, 1], {
    extrapolateRight: "clamp",
    extrapolateLeft: "clamp",
  });

  const fontFamily =
    '-apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif';

  return (
    <AbsoluteFill
      style={{
        background: "#0A0A0A",
        justifyContent: "center",
        alignItems: "center",
      }}
    >
      {/* Phase 1 */}
      <div
        style={{
          position: "absolute",
          opacity: text1Opacity,
          transform: `translateY(${text1Y}px)`,
        }}
      >
        <p
          style={{
            fontSize: 44,
            fontFamily,
            fontWeight: 300,
            color: "rgba(255,255,255,0.7)",
            textAlign: "center",
            margin: 0,
            padding: "0 80px",
            lineHeight: 1.5,
          }}
        >
          You screenshot 50 things a week.
        </p>
      </div>

      {/* Phase 2 */}
      <div
        style={{
          position: "absolute",
          opacity: text2Opacity,
          transform: `translateY(${text2Y}px)`,
        }}
      >
        <p
          style={{
            fontSize: 44,
            fontFamily,
            fontWeight: 300,
            color: "rgba(255,255,255,0.7)",
            textAlign: "center",
            margin: 0,
            padding: "0 80px",
            lineHeight: 1.5,
          }}
        >
          They sit in your camera roll.{"\n"}Forgotten.{" "}
          <span style={{ color: "#fff", fontWeight: 600 }}>Dead data.</span>
        </p>
      </div>

      {/* Phase 3 */}
      <div
        style={{
          position: "absolute",
          opacity: text3Opacity,
        }}
      >
        <p
          style={{
            fontSize: 48,
            fontFamily,
            fontWeight: 400,
            color: "#fff",
            textAlign: "center",
            margin: 0,
            padding: "0 80px",
            lineHeight: 1.5,
          }}
        >
          What if every screenshot{"\n"}
          <span style={{ color: "#7C5CFC", fontWeight: 700 }}>
            came alive?
          </span>
        </p>
      </div>

      {/* Phase 4: Logo */}
      <div
        style={{
          position: "absolute",
          opacity: logoSpring,
          transform: `scale(${interpolate(logoSpring, [0, 1], [0.8, 1])})`,
          textAlign: "center",
        }}
      >
        <div
          style={{
            fontSize: 96,
            fontFamily,
            fontWeight: 800,
            color: "#FFFFFF",
            letterSpacing: -3,
          }}
        >
          Reshot
        </div>
        <div
          style={{
            fontSize: 28,
            fontFamily,
            fontWeight: 400,
            color: "rgba(255,255,255,0.5)",
            marginTop: 8,
            opacity: Math.max(0, taglineSpring),
            transform: `translateY(${interpolate(
              Math.max(0, taglineSpring),
              [0, 1],
              [10, 0]
            )}px)`,
          }}
        >
          Screenshots, alive.
        </div>
        <div
          style={{
            fontSize: 22,
            fontFamily,
            fontWeight: 500,
            color: "#7C5CFC",
            marginTop: 32,
            opacity: poweredOpacity,
          }}
        >
          Powered entirely by Claude
        </div>
      </div>
    </AbsoluteFill>
  );
};
