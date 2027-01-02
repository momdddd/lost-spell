; Build with NSIS 3 Unicode. Pass /DVERSION, /DROOT and /DOUTPUT.
; Add /DGAME_ONLY for a small installer without the Godot project.
Unicode true
RequestExecutionLevel user
SetCompressor /SOLID lzma
!include "MUI2.nsh"
Name "LOST SPELL ${VERSION}"
OutFile "${OUTPUT}"
BrandingText "LOST SPELL   /   ${VERSION}"
ShowInstDetails show
!define MUI_WELCOMEPAGE_TITLE "LOST SPELL   ·   ${VERSION}"
!ifdef GAME_ONLY
!define MUI_WELCOMEPAGE_TEXT "Новая версия игры будет сохранена в папке$\r$\n$\r$\n$DOCUMENTS\LOST SPELL\Игра\LostSpell-${VERSION}-Windows$\r$\n$\r$\nСтарые версии останутся на месте. Права администратора не нужны."
!else
!define MUI_WELCOMEPAGE_TEXT "Новая версия игры и исходный проект Godot будут сохранены в двух подпапках.$\r$\n$\r$\n$DOCUMENTS\LOST SPELL$\r$\n$\r$\nИгра → LostSpell-${VERSION}-Windows$\r$\nРазработка → LostSpell-${VERSION}-Godot$\r$\n$\r$\nСтарые версии останутся на месте. Установщик не меняет редактор Godot и не требует прав администратора."
!endif
!define MUI_FINISHPAGE_TITLE "Обновление готово"
!ifdef GAME_ONLY
!define MUI_FINISHPAGE_TEXT "Игра находится в папке «Документы → LOST SPELL → Игра»."
!else
!define MUI_FINISHPAGE_TEXT "Открыть игру можно из папки «Игра». Для редактирования открой в Godot файл game\project.godot из новой папки в «Разработка»."
!endif
!define MUI_FINISHPAGE_RUN "$DOCUMENTS\LOST SPELL\Игра\LostSpell-${VERSION}-Windows\LostSpell.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Запустить LOST SPELL"
!define MUI_FINISHPAGE_RUN_NOTCHECKED
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_LANGUAGE "Russian"

Function .onInit
  SetShellVarContext current
  StrCmp $DOCUMENTS "" no_folder
  StrCpy $INSTDIR "$DOCUMENTS\LOST SPELL"
  IfFileExists "$INSTDIR\Игра\LostSpell-${VERSION}-Windows\*.*" existing
  IfFileExists "$INSTDIR\Разработка\LostSpell-${VERSION}-Godot\*.*" existing
  Return
  existing:
    IfFileExists "$INSTDIR\Игра\LostSpell-${VERSION}-Windows\LostSpell.exe" 0 incomplete
    IfFileExists "$INSTDIR\Игра\LostSpell-${VERSION}-Windows\LostSpell.pck" 0 incomplete
    MessageBox MB_YESNO|MB_ICONINFORMATION "Игра ${VERSION} уже есть. Открыть папку с LostSpell.exe? Файлы не изменятся." IDNO stop
    ExecShell "open" "$INSTDIR\Игра\LostSpell-${VERSION}-Windows"
    stop:
    Abort
    incomplete:
    MessageBox MB_OK|MB_ICONINFORMATION "Одна из папок версии ${VERSION} уже существует. Чтобы сохранить твои правки, установка остановлена. Файлы не менялись."
    Abort
  no_folder:
    MessageBox MB_OK|MB_ICONSTOP "Не удалось найти папку «Документы»."
    Abort
FunctionEnd

Section
  SetOverwrite off
!ifndef GAME_ONLY
  SetOutPath "$INSTDIR\Разработка\LostSpell-${VERSION}-Godot"
  File /r "${ROOT}/Разработка/LostSpell-${VERSION}-Godot/*"
!endif
  SetOutPath "$INSTDIR\Игра\LostSpell-${VERSION}-Windows"
  File /r "${ROOT}/Игра/LostSpell-${VERSION}-Windows/*"
SectionEnd
