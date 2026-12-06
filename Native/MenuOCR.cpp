#include "BiteSafeOCR.h"
#include <tesseract/baseapi.h>
#include <cstdlib>
#include <cstring>
#include <memory>
#include <string>

char *BSReadMenu(const char *directory, const unsigned char *gray, int width, int height) {
    if (!directory || !gray || width <= 0 || height <= 0) return nullptr;
    tesseract::TessBaseAPI reader;
    if (reader.Init(directory, "eng", tesseract::OEM_LSTM_ONLY) != 0) return nullptr;
    reader.SetVariable("debug_file", "/dev/null");
    reader.SetPageSegMode(tesseract::PSM_SINGLE_BLOCK);
    reader.SetImage(gray, width, height, 1, width);
    reader.SetSourceResolution(300);
    if (reader.Recognize(nullptr) != 0) return nullptr;
    std::unique_ptr<tesseract::ResultIterator> it(reader.GetIterator());
    if (!it) return nullptr;
    std::string text;
    do {
        std::unique_ptr<char[]> word(it->GetUTF8Text(tesseract::RIL_WORD));
        if (!word) continue;
        if (!text.empty()) text += it->IsAtBeginningOf(tesseract::RIL_TEXTLINE) ? '\n' : ' ';
        text += it->Confidence(tesseract::RIL_WORD) >= 65 ? word.get() : "?";
    } while (it->Next(tesseract::RIL_WORD));
    return strdup(text.c_str());
}
void BSFreeMenuRead(char *text) { free(text); }
