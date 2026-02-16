import React from "react";
import { OffthreadVideo, Sequence, staticFile, useVideoConfig } from "remotion";

/*
 * Plays a single video file with a speed ramp:
 *   normalStart → speedUpStart  : normal speed (1x)
 *   speedUpStart → speedUpEnd   : fast speed (speedFactor)
 *   speedUpEnd → videoEnd       : normal speed (1x)
 *
 * All times in SECONDS of the original video.
 * Returns the total frames needed in the composition.
 */

interface SpeedRampSegment {
  // Seconds in the ORIGINAL video
  videoStart: number;
  videoEnd: number;
  playbackRate: number;
}

export function calcSpeedRampFrames(
  segments: SpeedRampSegment[],
  fps: number
): { totalFrames: number; segmentFrames: number[] } {
  const segmentFrames = segments.map((s) => {
    const videoDuration = s.videoEnd - s.videoStart;
    return Math.round((videoDuration * fps) / s.playbackRate);
  });
  return { totalFrames: segmentFrames.reduce((a, b) => a + b, 0), segmentFrames };
}

export const SpeedRampVideo: React.FC<{
  src: string;
  segments: SpeedRampSegment[];
  style?: React.CSSProperties;
}> = ({ src, segments, style }) => {
  const { fps } = useVideoConfig();

  let compositionFrame = 0;

  return (
    <>
      {segments.map((segment, i) => {
        const videoDurationSec = segment.videoEnd - segment.videoStart;
        const durationInFrames = Math.round(
          (videoDurationSec * fps) / segment.playbackRate
        );
        const startFrom = Math.round(segment.videoStart * fps);
        const from = compositionFrame;
        compositionFrame += durationInFrames;

        return (
          <Sequence
            key={i}
            from={from}
            durationInFrames={durationInFrames}
          >
            <OffthreadVideo
              src={staticFile(src)}
              startFrom={startFrom}
              playbackRate={segment.playbackRate}
              style={style ?? { width: "100%", height: "100%", objectFit: "cover" }}
            />
          </Sequence>
        );
      })}
    </>
  );
};
