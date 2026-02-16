import React from "react";
import { Composition } from "remotion";
import { ReshotDemo } from "./ReshotDemo";

// 1080x1920 portrait (iPhone), 30fps
// At SPEED=2: ~2900 frames (~1:37). Padding to 3600 for safety.
export const RemotionRoot: React.FC = () => {
  return (
    <>
      <Composition
        id="ReshotDemo"
        component={ReshotDemo}
        durationInFrames={3600}
        fps={30}
        width={1080}
        height={1920}
      />
    </>
  );
};
