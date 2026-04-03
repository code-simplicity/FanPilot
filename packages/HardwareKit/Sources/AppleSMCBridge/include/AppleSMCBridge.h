#ifndef APPLE_SMC_BRIDGE_H
#define APPLE_SMC_BRIDGE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

int FPAppleSMCIsPrivileged(void);
int FPAppleSMCReadFloat(const char *key, float *value);
int FPAppleSMCReadUInt32(const char *key, uint32_t *value, uint32_t *size);
int FPAppleSMCWriteFloat(const char *key, float value);
int FPAppleSMCWriteUInt8(const char *key, uint8_t value);
int FPAppleSMCClose(void);
const char *FPAppleSMCErrorString(int errorCode);

#ifdef __cplusplus
}
#endif

#endif
