// Send a file into a specific MTP folder (by object id) and list that folder afterwards.
// usage: sendprg <local file> <remote name> <parent folder id>
#include <libmtp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

int main(int argc, char **argv) {
    if (argc != 4) {
        fprintf(stderr, "usage: %s <local file> <remote name> <parent folder id>\n", argv[0]);
        return 2;
    }
    const char *local = argv[1];
    uint32_t parent = (uint32_t)strtoul(argv[3], NULL, 10);

    struct stat sb;
    if (stat(local, &sb) != 0) {
        perror("stat");
        return 2;
    }

    LIBMTP_Init();
    LIBMTP_mtpdevice_t *dev = LIBMTP_Get_First_Device();
    if (dev == NULL) {
        fprintf(stderr, "no MTP device\n");
        return 1;
    }
    if (LIBMTP_Get_Storage(dev, LIBMTP_STORAGE_SORTBY_NOTSORTED) != 0 || dev->storage == NULL) {
        fprintf(stderr, "could not read storage\n");
        LIBMTP_Dump_Errorstack(dev);
        LIBMTP_Release_Device(dev);
        return 1;
    }
    uint32_t storage = dev->storage->id;
    printf("storage id %u (%s)\n", storage, dev->storage->StorageDescription);

    LIBMTP_file_t *f = LIBMTP_new_file_t();
    f->filename = strdup(argv[2]);
    f->filesize = (uint64_t)sb.st_size;
    f->filetype = LIBMTP_FILETYPE_UNKNOWN;
    f->parent_id = parent;
    f->storage_id = storage;

    int rc = LIBMTP_Send_File_From_File(dev, local, f, NULL, NULL);
    if (rc != 0) {
        printf("send FAILED\n");
        LIBMTP_Dump_Errorstack(dev);
        LIBMTP_Clear_Errorstack(dev);
    } else {
        printf("sent %s (%llu bytes) as object %u\n", argv[2], (unsigned long long)f->filesize, f->item_id);
    }

    printf("folder %u now contains:\n", parent);
    LIBMTP_file_t *files = LIBMTP_Get_Files_And_Folders(dev, storage, parent);
    for (LIBMTP_file_t *p = files; p != NULL; p = p->next) {
        printf("  %-30s %llu bytes\n", p->filename, (unsigned long long)p->filesize);
    }

    LIBMTP_Release_Device(dev);
    return rc == 0 ? 0 : 1;
}
