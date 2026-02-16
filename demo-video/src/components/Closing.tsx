import React from "react";
import {
  AbsoluteFill,
  useCurrentFrame,
  useVideoConfig,
  interpolate,
  spring,
} from "remotion";

export const Closing: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const fontFamily =
    '-apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif';

  const logoSpring = spring({
    frame,
    fps,
    config: { damping: 15, mass: 0.8 },
    durationInFrames: 25,
  });

  const taglineOpacity = interpolate(frame, [20, 40], [0, 1], {
    extrapolateRight: "clamp",
    extrapolateLeft: "clamp",
  });

  const techOpacity = interpolate(frame, [50, 70], [0, 1], {
    extrapolateRight: "clamp",
    extrapolateLeft: "clamp",
  });

  const builtWithOpacity = interpolate(frame, [80, 100], [0, 1], {
    extrapolateRight: "clamp",
    extrapolateLeft: "clamp",
  });

  return (
    <AbsoluteFill
      style={{
        background: "#0A0A0A",
        justifyContent: "center",
        alignItems: "center",
      }}
    >
      {/* Logo */}
      <div
        style={{
          opacity: logoSpring,
          transform: `scale(${interpolate(logoSpring, [0, 1], [0.9, 1])})`,
          textAlign: "center",
        }}
      >
        <div
          style={{
            fontSize: 88,
            fontFamily,
            fontWeight: 800,
            color: "#FFFFFF",
            letterSpacing: -3,
          }}
        >
          Reshot
        </div>
      </div>

      {/* Tagline */}
      <div
        style={{
          position: "absolute",
          top: "55%",
          opacity: taglineOpacity,
          textAlign: "center",
          width: "100%",
        }}
      >
        <div
          style={{
            fontSize: 36,
            fontFamily,
            fontWeight: 400,
            color: "rgba(255,255,255,0.6)",
          }}
        >
          Screenshots, alive.
        </div>
      </div>

      {/* Tech stack */}
      <div
        style={{
          position: "absolute",
          bottom: 260,
          opacity: techOpacity,
          textAlign: "center",
          width: "100%",
        }}
      >
        <div
          style={{
            fontSize: 20,
            fontFamily,
            fontWeight: 500,
            color: "rgba(255,255,255,0.35)",
            letterSpacing: 2,
            textTransform: "uppercase",
          }}
        >
          Built with
        </div>
      </div>

      {/* Logos / tech names */}
      <div
        style={{
          position: "absolute",
          bottom: 160,
          opacity: builtWithOpacity,
          display: "flex",
          gap: 40,
          justifyContent: "center",
          width: "100%",
        }}
      >
        {["Claude Sonnet 4.5", "Supabase", "SwiftUI"].map((tech, i) => (
          <div
            key={tech}
            style={{
              fontSize: 22,
              fontFamily,
              fontWeight: 600,
              color: "#7C5CFC",
              opacity: interpolate(
                frame,
                [80 + i * 10, 100 + i * 10],
                [0, 1],
                { extrapolateRight: "clamp", extrapolateLeft: "clamp" }
              ),
            }}
          >
            {tech}
          </div>
        ))}
      </div>

      {/* Zero hardcoded logic */}
      <div
        style={{
          position: "absolute",
          bottom: 100,
          opacity: interpolate(frame, [110, 130], [0, 1], {
            extrapolateRight: "clamp",
            extrapolateLeft: "clamp",
          }),
          textAlign: "center",
          width: "100%",
        }}
      >
        <div
          style={{
            fontSize: 18,
            fontFamily,
            fontWeight: 400,
            color: "rgba(255,255,255,0.3)",
          }}
        >
          Every feature powered by Claude. Zero hardcoded logic.
        </div>
      </div>
    </AbsoluteFill>
  );
};
