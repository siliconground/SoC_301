/******************************************************************************
 * 7. Timer with Switch & LED  (Zybo Z7-20)
 *
 *  - AXI Timer(타이머 0)가 일정 주기마다 인터럽트(IRQ_F2P[0] = GIC 61번)를 발생
 *  - ISR(timer_isr)은 tick을 1 증가시키고 LD0~LD3에 2진수로 표시
 *  - main은 SW0~SW1을 읽어 타이머 주기를 1 / 2 / 4 / 8 Hz 로 변경
 *
 *  AXI GPIO  : CH1 = sw  (입력 4bit),  CH2 = led (출력 4bit)
 *  AXI Timer : Generate 모드, 다운 카운트, 자동 재로드
 *              주기 = (TLR + 2) x 클럭 주기    (PG079)
 ******************************************************************************/
#include "xparameters.h"    // 주소 정의
#include "xil_io.h"         // Xil_In32, Xil_Out32
#include "xscugic.h"        // 인터럽트 컨트롤러(GIC)
#include "xil_exception.h"  // CPU 인터럽트 켜기
#include "xil_printf.h"

/* ---------- AXI GPIO 레지스터 ---------- */
#define GPIO_BASE   XPAR_AXI_GPIO_0_BASEADDR
#define SW_DATA     (GPIO_BASE + 0x000)     // CH1 : 스위치 읽기
#define LED_DATA    (GPIO_BASE + 0x008)     // CH2 : LED 쓰기

/* ---------- AXI Timer 레지스터 (타이머 0) ---------- */
#define TMR_BASE    XPAR_AXI_TIMER_0_BASEADDR
#define TCSR0       (TMR_BASE + 0x00)       // 제어/상태
#define TLR0        (TMR_BASE + 0x04)       // 로드 값
#define TCR0        (TMR_BASE + 0x08)       // 현재 카운터 값 (읽기 전용)

/* ---------- TCSR0 비트 ---------- */
#define TCSR_UDT    0x002   // bit1 : 1 = 다운 카운트
#define TCSR_ARHT   0x010   // bit4 : 1 = 자동 재로드
#define TCSR_LOAD   0x020   // bit5 : 1 = TLR 값을 카운터에 로드
#define TCSR_ENIT   0x040   // bit6 : 1 = 인터럽트 허용
#define TCSR_ENT    0x080   // bit7 : 1 = 타이머 동작
#define TCSR_TINT   0x100   // bit8 : 인터럽트 플래그 (1을 쓰면 지워짐)

/* ---------- 타이머 클럭 (FCLK_CLK0) ----------
 * Board Preset 적용 시 FCLK_CLK0 기본값 = 50 MHz
 * xparameters.h에 클럭 매크로가 있으면 그 값을 우선 사용         */
#if defined(XPAR_AXI_TIMER_0_CLOCK_FREQ_HZ)          /* Vitis Classic  */
#define TIMER_CLK_HZ  XPAR_AXI_TIMER_0_CLOCK_FREQ_HZ
#elif defined(XPAR_AXI_TIMER_0_CLOCK_FREQUENCY)      /* Vitis Unified (SDT) */
#define TIMER_CLK_HZ  XPAR_AXI_TIMER_0_CLOCK_FREQUENCY
#else
#define TIMER_CLK_HZ  50000000u                       /* 50 MHz */
#endif

#define TIMER_INTR_ID 61                    // IRQ_F2P[0] 의 번호

#ifdef SDT                                  // Vitis 버전 차이 (그대로 두기)
#define GIC_ID  XPAR_XSCUGIC_0_BASEADDR
#else
#define GIC_ID  XPAR_SCUGIC_0_DEVICE_ID
#endif

XScuGic gic;                                // 인터럽트 컨트롤러 변수
volatile u32 tick = 0;                      // ISR이 증가시키는 카운트

/* 원하는 주파수(Hz)에 맞춰 TLR 설정 : TLR = 클럭 / Hz - 2 */
static void timer_set_hz(u32 hz)
{
    Xil_Out32(TLR0, TIMER_CLK_HZ / hz - 2);
}

/* 타이머가 0에 도달할 때마다 자동 호출 */
void timer_isr(void *ref)
{
    tick++;                                         // ① 카운트 증가
    Xil_Out32(LED_DATA, tick & 0xF);                // ② LED에 2진수 표시
    Xil_Out32(TCSR0, Xil_In32(TCSR0) | TCSR_TINT);  // ③ 플래그 지우기
}

int main(void)
{
    u32 sw, old_sw = 0xFFFFFFFF, hz;

    // ① 타이머 준비 : 정지 → 주기 설정 → TLR 로드
    Xil_Out32(TCSR0, 0);
    timer_set_hz(1);                                // 1 Hz (1초)
    Xil_Out32(TCSR0, TCSR_LOAD);

    // ② GIC 초기화 + 61번 ↔ timer_isr 연결
    XScuGic_Config *cfg = XScuGic_LookupConfig(GIC_ID);
    XScuGic_CfgInitialize(&gic, cfg, cfg->CpuBaseAddress);
    XScuGic_SetPriorityTriggerType(&gic, TIMER_INTR_ID, 0xA0, 0x3);
    XScuGic_Connect(&gic, TIMER_INTR_ID,
                    (Xil_InterruptHandler)timer_isr, NULL);
    XScuGic_Enable(&gic, TIMER_INTR_ID);

    // ③ CPU가 인터럽트를 받도록 설정
    Xil_ExceptionRegisterHandler(XIL_EXCEPTION_ID_INT,
        (Xil_ExceptionHandler)XScuGic_InterruptHandler, &gic);
    Xil_ExceptionEnable();

    // ④ 타이머 시작 : 인터럽트 + 자동 재로드 + 다운 카운트 + 동작 = 0xD2
    Xil_Out32(TCSR0, TCSR_ENIT | TCSR_ARHT | TCSR_UDT | TCSR_ENT);
    xil_printf("Timer start!\r\n");

    // ⑤ main은 스위치만 확인 : SW1~SW0 → 1 / 2 / 4 / 8 Hz
    while (1) {
        sw = Xil_In32(SW_DATA) & 0x3;
        if (sw != old_sw) {
            old_sw = sw;
            hz = 1u << sw;
            timer_set_hz(hz);       // 다음 재로드부터 적용
            xil_printf("SW = %d -> %d Hz\r\n", (int)sw, (int)hz);
        }
    }
    return 0;
}
