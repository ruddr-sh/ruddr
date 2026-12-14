// Copyright 2013 The Flutter Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
//
// Ruddr (S444): the head above is this file's own as
// ThreadedInputConnectionProxyAdapterView.java of webview_flutter_android,
// by the Flutter Authors (github.com/flutter/plugins at 557d328), which
// 1.1.3 leaves out. The LICENSE file it names, which 1.1.3 doesn't carry:
//
// Copyright 2013 The Flutter Authors. All rights reserved.
//
// Redistribution and use in source and binary forms, with or without modification,
// are permitted provided that the following conditions are met:
//
//     * Redistributions of source code must retain the above copyright
//       notice, this list of conditions and the following disclaimer.
//     * Redistributions in binary form must reproduce the above
//       copyright notice, this list of conditions and the following
//       disclaimer in the documentation and/or other materials provided
//       with the distribution.
//     * Neither the name of Google Inc. nor the names of its
//       contributors may be used to endorse or promote products derived
//       from this software without specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
// ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
// WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR
// ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
// (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
// LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
// ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
// (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
// SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

package com.pichillilorenzo.flutter_inappwebview_android.webview.in_app_webview;

import android.os.Handler;
import android.os.IBinder;
import android.view.View;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputConnection;

/**
 * A fake View only exposed to InputMethodManager.
 *
 * https://github.com/flutter/plugins/blob/main/packages/webview_flutter/webview_flutter_android/android/src/main/java/io/flutter/plugins/webviewflutter/ThreadedInputConnectionProxyAdapterView.java
 */
final class ThreadedInputConnectionProxyAdapterView extends View {
    final Handler imeHandler;
    final IBinder windowToken;
    final View containerView;
    final View rootView;
    final View targetView;

    private boolean triggerDelayed = true;
    private boolean isLocked = false;
    private InputConnection cachedConnection;

    ThreadedInputConnectionProxyAdapterView(View containerView, View targetView, Handler imeHandler) {
        super(containerView.getContext());
        this.imeHandler = imeHandler;
        this.containerView = containerView;
        this.targetView = targetView;
        windowToken = containerView.getWindowToken();
        rootView = containerView.getRootView();
        setFocusable(true);
        setFocusableInTouchMode(true);
        setVisibility(VISIBLE);
    }

    /** Returns whether or not this is currently asynchronously acquiring an input connection. */
    boolean isTriggerDelayed() {
        return triggerDelayed;
    }

    /** Sets whether or not this should use its previously cached input connection. */
    void setLocked(boolean locked) {
        isLocked = locked;
    }

    /**
     * This is expected to be called on the IME thread. See the setup required for this in {@link
     * InputAwareWebView#checkInputConnectionProxy(View)}.
     *
     * <p>Delegates to ThreadedInputConnectionProxyView to get WebView's input connection.
     */
    @Override
    public InputConnection onCreateInputConnection(final EditorInfo outAttrs) {
        triggerDelayed = false;
        InputConnection inputConnection =
                (isLocked) ? cachedConnection : targetView.onCreateInputConnection(outAttrs);
        triggerDelayed = true;
        cachedConnection = inputConnection;
        return inputConnection;
    }

    @Override
    public boolean checkInputConnectionProxy(View view) {
        return true;
    }

    @Override
    public boolean hasWindowFocus() {
        // None of our views here correctly report they have window focus because of how we're embedding
        // the platform view inside of a virtual display.
        return true;
    }

    @Override
    public View getRootView() {
        return rootView;
    }

    @Override
    public boolean onCheckIsTextEditor() {
        return true;
    }

    @Override
    public boolean isFocused() {
        return true;
    }

    @Override
    public IBinder getWindowToken() {
        return windowToken;
    }

    @Override
    public Handler getHandler() {
        return imeHandler;
    }
}