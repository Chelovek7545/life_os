#ifndef RUNNER_CANVAS_CLIPBOARD_H_
#define RUNNER_CANVAS_CLIPBOARD_H_

#include <flutter/binary_messenger.h>
#include <windows.h>

void RegisterCanvasClipboard(flutter::BinaryMessenger* messenger, HWND window);

#endif  // RUNNER_CANVAS_CLIPBOARD_H_
