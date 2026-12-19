#include <libmtp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
/* send <parent-folder-name-path e.g. GARMIN/Apps> <local> <remote-name> */
static uint32_t find(LIBMTP_mtpdevice_t *d, uint32_t storage, uint32_t parent, const char *name) {
    LIBMTP_file_t *f = LIBMTP_Get_Files_And_Folders(d, storage, parent), *n; uint32_t id = 0;
    while (f) { if (!id && f->filetype == LIBMTP_FILETYPE_FOLDER && strcasecmp(f->filename, name) == 0) id = f->item_id; n = f->next; LIBMTP_destroy_file_t(f); f = n; }
    return id;
}
int main(int argc, char **argv) {
    LIBMTP_Init();
    LIBMTP_raw_device_t *raw; int n = 0;
    if (LIBMTP_Detect_Raw_Devices(&raw, &n) != LIBMTP_ERROR_NONE || n < 1) { printf("no device\n"); return 1; }
    LIBMTP_mtpdevice_t *d = LIBMTP_Open_Raw_Device_Uncached(&raw[0]);
    if (!d) { printf("cannot open\n"); return 1; }
    LIBMTP_Get_Storage(d, LIBMTP_STORAGE_SORTBY_NOTSORTED);
    uint32_t st = d->storage->id;
    uint32_t g = find(d, st, LIBMTP_FILES_AND_FOLDERS_ROOT, "GARMIN");
    uint32_t a = g ? find(d, st, g, "Apps") : 0;
    printf("storage %u garmin %u apps %u\n", st, g, a);
    if (!a) { LIBMTP_Release_Device(d); return 2; }
    if (argc == 1) {   /* list */
        LIBMTP_file_t *f = LIBMTP_Get_Files_And_Folders(d, st, a);
        for (; f; f = f->next) printf("  %u  %s  %llu\n", f->item_id, f->filename, (unsigned long long)f->filesize);
    }
    if (argc > 2 && strcmp(argv[1], "--delete") == 0) {
        for (int i = 2; i < argc; i++) { int r = LIBMTP_Delete_Object(d, (uint32_t)strtoul(argv[i], NULL, 10)); printf("delete %s : %s\n", argv[i], r == 0 ? "ok" : "FAILED"); }
        LIBMTP_Release_Device(d); return 0;
    }
    for (int i = 1; i + 1 < argc; i += 2) {
        struct stat sb; if (stat(argv[i], &sb)) { printf("missing %s\n", argv[i]); continue; }
        LIBMTP_file_t *nf = LIBMTP_new_file_t();
        nf->filename = strdup(argv[i + 1]); nf->filesize = sb.st_size; nf->filetype = LIBMTP_FILETYPE_UNKNOWN;
        nf->parent_id = a; nf->storage_id = st;
        int r = LIBMTP_Send_File_From_File(d, argv[i], nf, NULL, NULL);
        printf("%s -> %s : %s\n", argv[i], argv[i + 1], r == 0 ? "ok" : "FAILED");
        if (r) LIBMTP_Dump_Errorstack(d);
        LIBMTP_destroy_file_t(nf);
    }
    LIBMTP_Release_Device(d); return 0;
}
