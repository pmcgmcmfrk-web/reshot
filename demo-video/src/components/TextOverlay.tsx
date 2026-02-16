import React from "react";
import {
  useCurrentFrame,
  useVideoConfig,
  interpolate,
  spring,
  Easing,
} from "remotion";

// Animated text that slides up and fades in, then fades out near the end
export const TextOverlay: React.FC<{
  text: string;
  position?: "top" | "bottom" | "center";
  fontSize?: number;
  color?: string;
  durationInFrames: number;
  style?: React.CSSProperties;
}> = ({
  text,
  position = "bottom",
  fontSize = 36,
  color = "#FFFFFF",
  durationInFrames,
  style,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // Spring entrance
  const entrance = spring({
    frame,
    fps,
    config: { damping: 20, mass: 0.8 },
    durationInFrames: 20,
  });

  // Fade out in last 15 frames
  const fadeOutStart = durationInFrames - 15;
  const opacity = interpolate(
    frame,
    [0, 10, fadeOutStart, durationInFrames],
    [0, 1, 1, 0],
    { extrapolateRight: "clamp" }
  );

  const translateY = interpolate(entrance, [0, 1], [30, 0]);

  const positionStyle: React.CSSProperties =
    position === "top"
      ? { top: 80 }
      : position === "center"
        ? { top: "50%", transform: `translateY(calc(-50% + ${translateY}px))` }
        : { bottom: 120 };

  return (
    <div
      style={{
        position: "absolute",
        left: 60,
        right: 60,
        opacity,
        transform:
          position !== "center" ? `translateY(${translateY}px)` : undefined,
        ...positionStyle,
        ...style,
      }}
    >
      <div
        style={{
          background: "rgba(0, 0, 0, 0.65)",
          backdropFilter: "blur(20px)",
          borderRadius: 16,
          padding: "16px 24px",
          border: "1px solid rgba(255,255,255,0.1)",
        }}
      >
        <p
          style={{
            fontSize,
            fontFamily:
              '-apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif',
            fontWeight: 500,
            color,
            margin: 0,
            lineHeight: 1.4,
            textAlign: "center",
          }}
        >
          {text}
        </p>
      </div>
    </div>
  );
};
