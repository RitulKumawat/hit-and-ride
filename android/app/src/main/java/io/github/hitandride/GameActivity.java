package io.github.hitandride;

import org.libsdl.app.SDLActivity;

public class GameActivity extends SDLActivity {
    @Override protected String[] getLibraries() { return new String[] { "c++_shared", "SDL3", "main" }; }

    // adb shell am start -n io.github.hitandride/.GameActivity --es args "'LOG=1;DEMO=1'"
    @Override protected String[] getArguments() {
        String a = getIntent().getStringExtra("args");
        return a == null ? new String[0] : a.split(";");          // ; between them: KEYS has spaces inside
    }
}
