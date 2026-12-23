// Plays the phone's part in the tests, on Linux: a keychain and a shop read from a script file.
#include <cstdlib>
#include <fstream>
#include <string>
#include "bridge.h"
void mw_start() {}
void mw_send(const char *json) {
	std::string s(json), dir = getenv("MW_STAND_IN") ? getenv("MW_STAND_IN") : "";
	std::ofstream(dir + "/log", std::ios::app) << s << "\n";
	size_t a = s.find("\"do\":\"");
	if (a == std::string::npos) return;
	a += 6;
	std::ifstream f(dir + "/" + s.substr(a, s.find('"', a) - a));      // one answer a line
	for (std::string l; std::getline(f, l);)
		if (!l.empty()) mw_answer(l.c_str());
}
