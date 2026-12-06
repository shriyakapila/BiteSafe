#pragma once
#ifdef __cplusplus
extern "C" {
#endif
char *BSReadMenu(const char *directory, const unsigned char *gray, int width, int height);
void BSFreeMenuRead(char *text);
#ifdef __cplusplus
}
#endif
