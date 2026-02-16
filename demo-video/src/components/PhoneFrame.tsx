import React from "react";
import { AbsoluteFill, OffthreadVideo, staticFile } from "remotion";

// iPhone frame that wraps around a simulator recording.
// Pass `children` instead of `clipSrc` when using SpeedRampVideo.
export const PhoneFrame: React.FC<{
  clipSrc?: string;
  playbackRate?: number;
  startFrom?: number;
  children?: React.ReactNode;
}> = ({ clipSrc, playbackRate = 1, startFrom = 0, children }) => {
  // Phone dimensions within the 1080x1920 canvas
  const phoneWidth = 920;
  const phoneHeight = 1780;
  const borderRadius = 60;
  const bezelWidth = 4;

  return (
    <AbsoluteFill
      style={{
        justifyContent: "center",
        alignItems: "center",
        background: "#0A0A0A",
      }}
    >
      {/* Phone outer shell */}
      <div
        style={{
          width: phoneWidth + bezelWidth * 2,
          height: phoneHeight + bezelWidth * 2,
          borderRadius: borderRadius + bezelWidth,
          background: "linear-gradient(145deg, #2A2A2A, #1A1A1A)",
          display: "flex",
          justifyContent: "center",
          alignItems: "center",
          boxShadow: "0 20px 80px rgba(0,0,0,0.8), 0 0 0 1px rgba(255,255,255,0.05)",
        }}
      >
        {/* Screen area */}
        <div
          style={{
            width: phoneWidth,
            height: phoneHeight,
            borderRadius,
            overflow: "hidden",
            position: "relative",
          }}
        >
          {children ?? (
            <OffthreadVideo
              src={staticFile(clipSrc!)}
              style={{
                width: "100%",
                height: "100%",
                objectFit: "cover",
              }}
              playbackRate={playbackRate}
              startFrom={startFrom}
            />
          )}

          {/* Dynamic Island */}
          <div
            style={{
              position: "absolute",
              top: 12,
              left: "50%",
              transform: "translateX(-50%)",
              width: 126,
              height: 37,
              background: "#000",
              borderRadius: 20,
            }}
          />
        </div>
      </div>
    </AbsoluteFill>
  );
};
