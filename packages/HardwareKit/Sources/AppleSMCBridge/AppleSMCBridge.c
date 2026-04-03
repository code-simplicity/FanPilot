#include "AppleSMCBridge.h"

#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <mach/mach_error.h>
#include <pthread.h>
#include <stdbool.h>
#include <string.h>
#include <unistd.h>

typedef struct {
    char major;
    char minor;
    char build;
    char reserved;
    uint16_t release;
} SMCKeyData_vers_t;

typedef struct {
    uint16_t version;
    uint16_t length;
    uint32_t cpuPLimit;
    uint32_t gpuPLimit;
    uint32_t memPLimit;
} SMCKeyData_pLimitData_t;

typedef struct {
    uint32_t dataSize;
    uint32_t dataType;
    uint8_t dataAttributes;
} SMCKeyData_keyInfo_t;

typedef struct {
    uint32_t key;
    SMCKeyData_vers_t vers;
    SMCKeyData_pLimitData_t pLimitData;
    SMCKeyData_keyInfo_t keyInfo;
    uint8_t result;
    uint8_t status;
    uint8_t data8;
    uint32_t data32;
    uint8_t bytes[32];
} SMCKeyData_t;

static const uint32_t FPAppleSMCSelector = 2;
static const uint8_t FPAppleSMCReadBytesCommand = 5;
static const uint8_t FPAppleSMCWriteBytesCommand = 6;
static const uint8_t FPAppleSMCReadKeyInfoCommand = 9;

static pthread_mutex_t smcMutex = PTHREAD_MUTEX_INITIALIZER;
static io_connect_t smcConnection = IO_OBJECT_NULL;

static uint32_t FPAppleSMCKeyFromString(const char *str) {
    return ((uint32_t)str[0] << 24) | ((uint32_t)str[1] << 16) | ((uint32_t)str[2] << 8) | (uint32_t)str[3];
}

static int FPAppleSMCEnsureOpenLocked(void) {
    if (smcConnection != IO_OBJECT_NULL) {
        return 0;
    }

    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (service == IO_OBJECT_NULL) {
        return (int)kIOReturnNotFound;
    }

    kern_return_t result = IOServiceOpen(service, mach_task_self(), 0, &smcConnection);
    IOObjectRelease(service);

    if (result != KERN_SUCCESS) {
        smcConnection = IO_OBJECT_NULL;
    }

    return (int)result;
}

static int FPAppleSMCCallLocked(const SMCKeyData_t *input, SMCKeyData_t *output) {
    int openResult = FPAppleSMCEnsureOpenLocked();
    if (openResult != 0) {
        return openResult;
    }

    size_t outputSize = sizeof(*output);
    memset(output, 0, sizeof(*output));
    return (int)IOConnectCallStructMethod(
        smcConnection,
        FPAppleSMCSelector,
        input,
        sizeof(*input),
        output,
        &outputSize
    );
}

static int FPAppleSMCReadKeyLocked(const char *key, uint32_t *size, uint32_t *type, uint8_t bytes[32]) {
    SMCKeyData_t input;
    SMCKeyData_t output;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));

    input.key = FPAppleSMCKeyFromString(key);
    input.data8 = FPAppleSMCReadKeyInfoCommand;

    int result = FPAppleSMCCallLocked(&input, &output);
    if (result != 0) {
        return result;
    }

    *size = output.keyInfo.dataSize;
    *type = output.keyInfo.dataType;

    input.keyInfo.dataSize = *size;
    input.keyInfo.dataType = *type;
    input.data8 = FPAppleSMCReadBytesCommand;

    memset(&output, 0, sizeof(output));
    result = FPAppleSMCCallLocked(&input, &output);
    if (result != 0) {
        return result;
    }

    memcpy(bytes, output.bytes, 32);
    return 0;
}

static int FPAppleSMCWriteKeyLocked(const char *key, uint32_t expectedSize, uint32_t expectedType, const void *value, size_t valueSize) {
    uint32_t actualSize = 0;
    uint32_t actualType = 0;
    uint8_t ignored[32] = {0};
    int result = FPAppleSMCReadKeyLocked(key, &actualSize, &actualType, ignored);
    if (result != 0) {
        return result;
    }

    if (actualSize != expectedSize || actualType != expectedType || valueSize != expectedSize) {
        return (int)kIOReturnBadArgument;
    }

    SMCKeyData_t input;
    SMCKeyData_t output;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));

    input.key = FPAppleSMCKeyFromString(key);
    input.keyInfo.dataSize = actualSize;
    input.keyInfo.dataType = actualType;
    input.data8 = FPAppleSMCWriteBytesCommand;
    memcpy(input.bytes, value, valueSize);

    return FPAppleSMCCallLocked(&input, &output);
}

int FPAppleSMCIsPrivileged(void) {
    return geteuid() == 0 ? 1 : 0;
}

int FPAppleSMCReadFloat(const char *key, float *value) {
    uint32_t size = 0;
    uint32_t type = 0;
    uint8_t bytes[32] = {0};

    pthread_mutex_lock(&smcMutex);
    int result = FPAppleSMCReadKeyLocked(key, &size, &type, bytes);
    pthread_mutex_unlock(&smcMutex);

    if (result != 0) {
        return result;
    }

    if (size != 4 || type != FPAppleSMCKeyFromString("flt ")) {
        return (int)kIOReturnBadArgument;
    }

    memcpy(value, bytes, sizeof(float));
    return 0;
}

int FPAppleSMCReadUInt32(const char *key, uint32_t *value, uint32_t *size) {
    uint32_t dataSize = 0;
    uint32_t type = 0;
    uint8_t bytes[32] = {0};

    pthread_mutex_lock(&smcMutex);
    int result = FPAppleSMCReadKeyLocked(key, &dataSize, &type, bytes);
    pthread_mutex_unlock(&smcMutex);

    if (result != 0) {
        return result;
    }

    if (!(type == FPAppleSMCKeyFromString("ui8 ") || type == FPAppleSMCKeyFromString("ui16") || type == FPAppleSMCKeyFromString("ui32"))) {
        return (int)kIOReturnBadArgument;
    }

    uint32_t total = 0;
    for (uint32_t i = 0; i < dataSize; i++) {
        total = (total << 8) | bytes[i];
    }

    *value = total;
    *size = dataSize;
    return 0;
}

int FPAppleSMCWriteFloat(const char *key, float value) {
    pthread_mutex_lock(&smcMutex);
    int result = FPAppleSMCWriteKeyLocked(key, 4, FPAppleSMCKeyFromString("flt "), &value, sizeof(value));
    pthread_mutex_unlock(&smcMutex);
    return result;
}

int FPAppleSMCWriteUInt8(const char *key, uint8_t value) {
    pthread_mutex_lock(&smcMutex);
    int result = FPAppleSMCWriteKeyLocked(key, 1, FPAppleSMCKeyFromString("ui8 "), &value, sizeof(value));
    pthread_mutex_unlock(&smcMutex);
    return result;
}

int FPAppleSMCClose(void) {
    pthread_mutex_lock(&smcMutex);
    if (smcConnection == IO_OBJECT_NULL) {
        pthread_mutex_unlock(&smcMutex);
        return 0;
    }

    kern_return_t result = IOServiceClose(smcConnection);
    smcConnection = IO_OBJECT_NULL;
    pthread_mutex_unlock(&smcMutex);
    return (int)result;
}

const char *FPAppleSMCErrorString(int errorCode) {
    return mach_error_string((mach_error_t)errorCode);
}
