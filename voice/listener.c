// LOST SPELL: offline voice input for Windows x64. UTF-8 source.
// stdin: + hold, - release, ! cancel, q exit. stdout: single-byte states.
// No audio, transcriptions or filenames cross the control pipe.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <mmsystem.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>

typedef struct VoskModel Model;
typedef struct VoskRecognizer Recognizer;
extern void vosk_set_log_level(int);
extern Model *vosk_model_new(const char *);
extern void vosk_model_free(Model *);
extern Recognizer *vosk_recognizer_new_grm(Model *, float, const char *);
extern void vosk_recognizer_set_words(Recognizer *, int);
extern int vosk_recognizer_accept_waveform_s(Recognizer *, const short *, int);
extern const char *vosk_recognizer_final_result(Recognizer *);
extern void vosk_recognizer_free(Recognizer *);

enum { RATE=16000, CHUNK=800, BLOCKS=80, LIMIT=BLOCKS*CHUNK };
static short pcm[LIMIT];
static WAVEHDR headers[BLOCKS];
static HWAVEIN mic;
static int prepared, metered;
static ULONGLONG started;
static Model *model;
static HANDLE output;
static int running=1;

// Vosk small-ru has a fixed lexicon. Spell each incantation using in-vocabulary
// sounds. Never dispatch on an individual syllable or on a partial transcript.
#define LIFT "вей капи ус"
#define HASTE "спи дариус"
#define CHANGE "тран сириус"
#define QUOTED(x) "\"" x "\""
// Repetition raises the grammar prior for the less distinct HASTE onset.
static const char grammar[] =
    "[" QUOTED(LIFT) "," QUOTED(HASTE) "," QUOTED(HASTE) ","
    QUOTED(HASTE) "," QUOTED(HASTE) "," QUOTED(HASTE) "," QUOTED(CHANGE) ","
    // Reject the old labels and the similar-sounding future freeze spell.
    "\"левитация\",\"ускорение\",\"мухомор\",\"фри зи ус\",\"[unk]\"]";

static void send_state(char code) {
    DWORD sent;
    if (!WriteFile(output,&code,1,&sent,NULL) || sent!=1) running=0;
}

// Match Vosk's complete final text and require a score for each component.
// The helper only processes JSON produced locally by the pinned Vosk library.
static char classify(const char *json) {
    static const struct {
        const char *text;
        int count;
        double floor, mean;
    } spells[] = {
        {QUOTED(LIFT), 3, .70, .80},
        {QUOTED(HASTE), 2, .52, .66},
        {QUOTED(CHANGE), 2, .70, .80}
    };
    if (!json) return '0';
    const char *t=strstr(json,"\"text\"");
    if (!t || !(t=strchr(t,':')) || !(t=strchr(t,'"'))) return '0';
    for (int i=0;i<3;i++) {
        if (strncmp(t,spells[i].text,strlen(spells[i].text))) continue;
        double sum=0;
        int count=0;
        const char *c=json;
        while ((c=strstr(c,"\"conf\""))) {
            if (!(c=strchr(c,':'))) return '0';
            char *end;
            double confidence=strtod(c+1,&end);
            if (!(confidence>=spells[i].floor && confidence<=1)) return '0';
            sum+=confidence;
            count++;
            c=end;
        }
        if (count==spells[i].count && sum>=spells[i].mean*count)
            return (char)('1'+i);
    }
    return '0';
}

static char recognize(int n) {
    if (n<RATE/4) return 'S';
    int voiced=0;
    for (int i=0;i<n;i++) if (abs((int)pcm[i])>150) voiced++;
    if (voiced<350) return 'S';
    Recognizer *r=vosk_recognizer_new_grm(model,RATE,grammar);
    if (!r) return 'F';
    vosk_recognizer_set_words(r,1);
    int ok=vosk_recognizer_accept_waveform_s(r,pcm,n);
    char code=ok<0 ? '0' : classify(vosk_recognizer_final_result(r));
    vosk_recognizer_free(r);
    return code;
}

static void finish_capture(int decode) {
    if (!mic) return;
    waveInReset(mic);
    int n=0;
    for (int i=0;i<prepared;i++) {
        WAVEHDR *h=headers+i;
        int count=(int)(h->dwBytesRecorded/sizeof(short));
        waveInUnprepareHeader(mic,h,sizeof(*h));
        if (count>0 && count<=CHUNK) {
            memmove(pcm+n,pcm+i*CHUNK,count*sizeof(short));
            n+=count;
        }
    }
    waveInClose(mic);
    mic=NULL;
    if (decode) send_state(recognize(n));
    SecureZeroMemory(pcm,sizeof(pcm));
}

static void start_capture(void) {
    WAVEFORMATEX fmt={WAVE_FORMAT_PCM,1,RATE,RATE*2,2,16,0};
    if (waveInOpen(&mic,WAVE_MAPPER,&fmt,0,0,CALLBACK_NULL)!=MMSYSERR_NOERROR) {
        mic=NULL;
        send_state('M');
        return;
    }
    prepared=metered=0;
    memset(headers,0,sizeof(headers));
    for (int i=0;i<BLOCKS;i++) {
        WAVEHDR *h=headers+i;
        h->lpData=(char *)(pcm+i*CHUNK);
        h->dwBufferLength=CHUNK*sizeof(short);
        if (waveInPrepareHeader(mic,h,sizeof(*h))) goto fail;
        prepared++;
        if (waveInAddBuffer(mic,h,sizeof(*h))) goto fail;
    }
    if (waveInStart(mic)) goto fail;
    started=GetTickCount64();
    send_state('O');
    return;
fail:
    finish_capture(0);
    send_state('M');
}

static void meter(void) {
    if (GetTickCount64()-started>=4000) {
        finish_capture(0);
        send_state('L');
        return;
    }
    int peak=-1;
    while (metered<prepared && (headers[metered].dwFlags & WHDR_DONE)) {
        for (int k=0;k<CHUNK;k++) {
            int value=abs((int)pcm[metered*CHUNK+k]);
            if (value>peak) peak=value;
        }
        metered++;
    }
    if (peak>=0) {
        int level=0;
        while (level<8 && peak>(80<<level)) level++;
        send_state((char)('a'+level));
    }
}

static void control(void) {
    HANDLE input=GetStdHandle(STD_INPUT_HANDLE);
    if (GetFileType(input)!=FILE_TYPE_PIPE) return;
    send_state('R');
    while (running) {
        DWORD count,got;
        if (!PeekNamedPipe(input,NULL,0,NULL,&count,NULL)) break;
        if (count) {
            char key;
            if (!ReadFile(input,&key,1,&got,NULL) || got!=1 || key=='q') break;
            if (key=='+' && !mic) start_capture();
            if (key=='-') finish_capture(1);
            if (key=='!') { finish_capture(0); send_state('X'); }
        } else {
            if (mic) meter();
            Sleep(mic ? 7 : 18);
        }
    }
    finish_capture(0);
}

int main(int argc,char **argv) {
    // Relative ASCII model path also works below a Cyrillic Windows username.
    wchar_t path[32768];
    DWORD len=GetModuleFileNameW(NULL,path,32768);
    if (!len || len>=32768) return 2;
    wchar_t *end=wcsrchr(path,L'\\');
    if (!end) return 2;
    *end=0;
    if (!SetCurrentDirectoryW(path)) return 2;
    output=GetStdHandle(STD_OUTPUT_HANDLE);
    vosk_set_log_level(-1);
    model=vosk_model_new("ru");
    if (!model) { send_state('F'); return 2; }
    if (argc==1) control();
    else if (!strcmp(argv[1],"--check")) {
        // Offline test only. Raw mono signed 16-bit 16 kHz fixtures.
        for (int i=2;i<argc;i++) {
            FILE *file=fopen(argv[i],"rb");
            if (!file) { send_state('F'); continue; }
            int n=(int)fread(pcm,sizeof(short),LIMIT,file);
            fclose(file);
            send_state(recognize(n));
            SecureZeroMemory(pcm,sizeof(pcm));
        }
    }
    vosk_model_free(model);
    return 0;
}
