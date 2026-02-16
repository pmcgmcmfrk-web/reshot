import React from "react";
import {
  AbsoluteFill,
  useCurrentFrame,
  useVideoConfig,
  interpolate,
  spring,
} from "remotion";

// Full-screen section title card with animated entrance
export const SectionTitle: React.FC<{
  title: string;
  subtitle?: string;
  accent?: string;
}> = ({ title, subtitle, accent = "#7C5CFC" }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const titleSpring = spring({
    frame,
    fps,
    config: { damping: 15, mass: 0.8 },
    durationInFrames: 25,
  });

  const subtitleSpring = spring({
    frame: frame - 8,
    fps,
    config: { damping: 15, mass: 0.8 },
    durationInFrames: 25,
  });

  const lineWidth = interpolate(titleSpring, [0, 1], [0, 120]);

  return (
    <AbsoluteFill
      style={{
        background: "#0A0A0A",
        justifyContent: "center",
        alignItems: "center",
      }}
    >
      {/* Accent line */}
      <div
        style={{
          width: lineWidth,
          height: 3,
          background: accent,
          borderRadius: 2,
          marginBottom: 24,
        }}
      />

      {/* Title */}
      <div
        style={{
          fontSize: 64,
          fontFamily:
            '-apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif',
          fontWeight: 700,
          color: "#FFFFFF",
          opacity: titleSpring,
          transform: `translateY(${interpolate(titleSpring, [0, 1], [20, 0])}px)`,
          letterSpacing: -1,
        }}
      >
        {title}
      </div>

      {/* Subtitle */}
      {subtitle && (
        <div
          style={{
            fontSize: 28,
            fontFamily:
              '-apple-system, BlinkMacSystemFont, "SF Pro Text", sans-serif',
            fontWeight: 400,
            color: "rgba(255,255,255,0.5)",
            marginTop: 12,
            opacity: Math.max(0, subtitleSpring),
            transform: `translateY(${interpolate(
              Math.max(0, subtitleSpring),
              [0, 1],
              [15, 0]
            )}px)`,
          }}
        >
          {subtitle}
        </div>
      )}
    </AbsoluteFill>
  );
};
