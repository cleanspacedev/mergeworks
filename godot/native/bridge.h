#pragma once
void mw_start();                       // called once, when the game's engine is up
void mw_send(const char *json);        // a request from the game
void mw_answer(const char *json);      // an answer for the game; may be called from any thread
