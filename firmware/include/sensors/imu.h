#pragma once
#include "core/data_struct.h"

class IMUSensor {
public:
    bool begin();          // false = WHO_AM_I 실패 (배선 확인)
    void read(IMUReading& out);

private:
    void    writeReg(uint8_t reg, uint8_t val);
    void    readRegs(uint8_t reg, uint8_t count, uint8_t* buf);
};
