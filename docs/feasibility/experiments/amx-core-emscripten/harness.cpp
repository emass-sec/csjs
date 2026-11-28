// Minimal host for the AMX core: provides the AMXX symbols that amx.cpp expects from the rest of AMX Mod X
// (only used by perf logging in amx_ExecPerf) and proves the objects link into a wasm that Node can start.
#include "amxmodx.h"
#include <stdio.h>
CLog g_log;
cvar_t *amxmodx_debug = nullptr, *amxmodx_perflog = nullptr;
CLog::CLog() {}
CLog::~CLog() {}
void CLog::Log(const char *fmt, ...) { (void)fmt; }
int main()
{
	printf("AMX core linked: amx_Exec=%p amx_Init=%p amx_Register=%p\n", (void*)&amx_Exec, (void*)&amx_Init, (void*)&amx_Register);
	return 0;
}
