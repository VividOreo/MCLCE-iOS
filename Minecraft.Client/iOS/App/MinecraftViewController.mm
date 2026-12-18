#import "MinecraftViewController.h"
#import "MetalView.h"
#import "TouchOverlayView.h"

#import <QuartzCore/CADisplayLink.h>
#import <GameController/GameController.h>
#import <CoreText/CoreText.h>

#include "RND_iOS_Stub.h"
#include "INP_iOS_Bridge.h"
#include "mcle_swf_bridge.h"
#include "ruffle_ios.h"
#include "MCLE_iOS_Audio.h"
#include "MCLE_iOS_Settings.h"
#include "../Game/MCLESaveList.h"
#include "../Game/MCLEStrings.h"
#include "../Game/MCLEHud.h"
#include "../Game/MCLETooltips.h"
#include "../Game/MCLEContainerMenu.h"
#include "../Game/MCLEKeyboard.h"
#include "../Game/MCLESignEntryMenu.h"
#include "../Game/MCLEInGameInfoMenu.h"
#include "../Game/MCLETutorialPopup.h"
#include "../Game/MCLESkinSelectMenu.h"
#include "../Game/MCLEDLC.h"
#include "../Game/MCLEStartGame.h"
#include "../Game/MCLETexturePacks.h"
#include "../Game/MCLEPlatformSkin.h"
#include "../../../upstream/Minecraft.Client/Windows64Media/strings.h"
#include "../../../upstream/Minecraft.Client/Windows64/Xbox_BuildVer.h"

#include <algorithm>
#include <atomic>
#include <vector>

extern "C" void mcle_game_tick(void);  // GameBootstrap.cpp
extern "C" int  mcle_game_start(const char *levelFolder);   // MCLEGameLoop.cpp
extern "C" int  mcle_game_load_status(int *percent);        // MCLEGameLoop.cpp
extern "C" int  mcle_game_load_is_new(void);                // MCLEGameLoop.cpp
extern "C" int  mcle_game_load_finding_seed(void);          // MCLEGameLoop.cpp
extern "C" void mcle_minecraft_main(void);                  // MCLEGameLoop.cpp
extern "C" void mcle_minecraft_init(void);                  // MCLEGameLoop.cpp
extern "C" int  mcle_level_generators_refresh(void);        // MCLEGameLoop.cpp
extern "C" const char* mcle_level_generator_name(int i);    // MCLEGameLoop.cpp
extern "C" int  mcle_game_start_level_gen(int i);           // MCLEGameLoop.cpp
extern "C" int  mcle_level_generator_is_tutorial(int i);    // MCLEGameLoop.cpp
extern "C" unsigned int mcle_level_generator_texture_pack(int i);   // MCLEGameLoop.cpp
extern "C" int  mcle_level_generator_requires_texture_pack(int i);  // MCLEGameLoop.cpp
extern "C" int  mcle_level_generator_in_creative(int i);    // MCLEGameLoop.cpp
extern "C" const char* mcle_level_generator_display_name(int i);    // MCLEGameLoop.cpp

// app.GetString(IDS_*)
static NSString* MCLEStr(int ids) {
    const char* s = mcle_string(ids);
    return (s && *s) ? [NSString stringWithUTF8String:s] : @"";
}

// CMinecraftApp::InitialiseTips + GetNextTip. Skin pack tip first, then
// the game tips (first one fixed, rest shuffled) with a trivia tip every
// third slot.
static int MCLENextTip(void) {
    static std::vector<int> order;
    static size_t next = 0;
    static bool shownSkinTip = false;
    if (!shownSkinTip) {
        shownSkinTip = true;
        return IDS_TIPS_GAMETIP_SKINPACKS;
    }
    if (order.empty()) {
        std::vector<int> game = { IDS_TIPS_GAMETIP_1, IDS_TIPS_GAMETIP_2, IDS_TIPS_GAMETIP_3, IDS_TIPS_GAMETIP_4, IDS_TIPS_GAMETIP_5, IDS_TIPS_GAMETIP_6, IDS_TIPS_GAMETIP_7, IDS_TIPS_GAMETIP_8, IDS_TIPS_GAMETIP_9, IDS_TIPS_GAMETIP_10, IDS_TIPS_GAMETIP_11, IDS_TIPS_GAMETIP_12, IDS_TIPS_GAMETIP_13, IDS_TIPS_GAMETIP_14, IDS_TIPS_GAMETIP_15, IDS_TIPS_GAMETIP_16, IDS_TIPS_GAMETIP_17, IDS_TIPS_GAMETIP_18, IDS_TIPS_GAMETIP_19, IDS_TIPS_GAMETIP_20, IDS_TIPS_GAMETIP_21, IDS_TIPS_GAMETIP_22, IDS_TIPS_GAMETIP_23, IDS_TIPS_GAMETIP_24, IDS_TIPS_GAMETIP_25, IDS_TIPS_GAMETIP_26, IDS_TIPS_GAMETIP_27, IDS_TIPS_GAMETIP_28, IDS_TIPS_GAMETIP_29, IDS_TIPS_GAMETIP_30, IDS_TIPS_GAMETIP_31, IDS_TIPS_GAMETIP_32, IDS_TIPS_GAMETIP_33, IDS_TIPS_GAMETIP_34, IDS_TIPS_GAMETIP_35, IDS_TIPS_GAMETIP_36, IDS_TIPS_GAMETIP_37, IDS_TIPS_GAMETIP_38, IDS_TIPS_GAMETIP_39, IDS_TIPS_GAMETIP_40, IDS_TIPS_GAMETIP_41, IDS_TIPS_GAMETIP_42, IDS_TIPS_GAMETIP_43, IDS_TIPS_GAMETIP_44, IDS_TIPS_GAMETIP_45, IDS_TIPS_GAMETIP_46, IDS_TIPS_GAMETIP_47, IDS_TIPS_GAMETIP_48, IDS_TIPS_GAMETIP_49, IDS_TIPS_GAMETIP_50 };
        std::vector<int> trivia = { IDS_TIPS_TRIVIA_1, IDS_TIPS_TRIVIA_2, IDS_TIPS_TRIVIA_3, IDS_TIPS_TRIVIA_4, IDS_TIPS_TRIVIA_5, IDS_TIPS_TRIVIA_6, IDS_TIPS_TRIVIA_7, IDS_TIPS_TRIVIA_8, IDS_TIPS_TRIVIA_9, IDS_TIPS_TRIVIA_10, IDS_TIPS_TRIVIA_11, IDS_TIPS_TRIVIA_12, IDS_TIPS_TRIVIA_13, IDS_TIPS_TRIVIA_14, IDS_TIPS_TRIVIA_15, IDS_TIPS_TRIVIA_16, IDS_TIPS_TRIVIA_17, IDS_TIPS_TRIVIA_18, IDS_TIPS_TRIVIA_19, IDS_TIPS_TRIVIA_20 };
        for (size_t i = game.size() - 1; i > 1; --i) std::swap(game[i], game[1 + arc4random_uniform((uint32_t)i)]);
        for (size_t i = trivia.size() - 1; i > 0; --i) std::swap(trivia[i], trivia[arc4random_uniform((uint32_t)(i + 1))]);
        size_t g = 0, t = 0;
        for (size_t i = 0; i < game.size() + trivia.size(); ++i) {
            if (i % 3 == 2 && t < trivia.size()) order.push_back(trivia[t++]);
            else if (g < game.size()) order.push_back(game[g++]);
            else order.push_back(trivia[t++]);
        }
    }
    if (next >= order.size()) next = 0;
    return order[next++];
}

// UIScene_LoadMenu state the bridge and the loading screen need.
static int  g_load_save_index = -1;
// UIScene_LoadMenu::m_levelGen, a mash-up pack's world in place of a save.
// -1 for none.
static int  g_load_level_gen = -1;
// UIScene_LoadOrJoinMenu::m_iDefaultButtonsC: Create New World and the level
// generators come before the saves
static int  g_load_default_buttons = 1;
// m_iMashUpButtonsC, the mash-up pack worlds among them
static int  g_load_mashup_buttons = 0;
// UIScene_LoadOrJoinMenu's m_iSaveListIndex and m_bIgnoreInput, and the
// control UIScene has the focus on (m_iFocusControl)
static int  g_load_save_list_index = 0;
static int  g_load_focus_control = -1;
static bool g_load_or_join_ignore_input = false;
static int  g_load_game_mode = 0;              // GameType id: 0 survival, 1 creative, 2 adventure
std::wstring mcle_format_html_string(int iPad, const std::wstring& desc); // Game/MCLEHowToPlay.cpp

static NSString* MCLELoadGameModeLabel(void) {
    switch (g_load_game_mode) {
        case 1:  return MCLEStr(IDS_GAMEMODE_CREATIVE);
        case 2:  return MCLEStr(IDS_GAMEMODE_ADVENTURE);
        default: return MCLEStr(IDS_GAMEMODE_SURVIVAL);
    }
}
static bool g_load_has_been_in_creative = false;
static bool g_load_is_save_owner = true;       // m_bIsSaveOwner
// Opened from the save list, not come back to from More Options
static bool g_load_menu_fresh = false;
static bool g_loading_world = false;
// IUIScene_StartGame::m_MoreOptionsParams of the LoadMenu or CreateWorldMenu
// that's up. LaunchMoreOptionsMenu changes it.
static MCLELaunchMoreOptions g_start_options;
// UIScene_CreateWorldMenu. It stays alive under LaunchMoreOptionsMenu.
static NSString* g_create_world_name = @"";   // m_worldName
static int  g_create_game_mode_id = 0;         // m_iGameModeId
static bool g_create_game_mode_creative = false;
static bool g_create_ignore_input = false;
// IUIScene_StartGame's texture pack list on the LoadMenu or CreateWorldMenu:
// m_currentTexturePackIndex, m_texturePackDescDisplayed, and m_bIgnoreInput
// while the DLC packs it lists are still being mounted
static int  g_texture_pack_index = 0;
static bool g_texture_pack_desc_displayed = false;
static bool g_texture_pack_waiting_for_dlc = false;
// UIScene_LaunchMoreOptionsMenu: m_tabIndex, 0 world options, 1 game options
static int  g_more_options_tab = 0;
static bool g_more_options_ignore_input = false;
static void MCLEMoreOptionsTooltips(void);
// UIScene_PauseMenu is up and the single player game is paused under it
static bool g_world_paused = false;
// UIScene_DeathMenu is up
static bool g_world_dead = false;
// A container menu (UIScene_InventoryMenu) is up over the running world
static bool g_world_container = false;
// A container scene's movie is going back up for its reloadMovie, after the
// scene that was over it went
static bool g_container_reloading = false;
// The same for a front end menu, after the keyboard over it went
static bool g_menu_reloading = false;
// The container scenes up are UIScene_InGameInfoMenu's, which isn't a
// container menu or one that holds off the autosave
static bool g_world_info = false;
static bool MCLELabelAt(const char* path, std::wstring* label);
// Exit Game: FullscreenProgress is up while the world is torn down
static bool g_exiting_world = false;
// UIScene_ConnectingProgress is up while the player changes level, until the
// change it waits for is done (and the respawn, after the End poem)
static bool g_world_connecting = false;
static bool g_connecting_respawn = false;
static int g_level_changes_seen = 0;
static int g_respawns_seen = 0;
// UIScene_EndPoem is up after the End's exit portal
static bool g_world_won = false;
static int g_wins_seen = 0;
// UIScene_FullscreenProgress is up while the server saves, for the pause
// menu's Save or an autosave, over the game (0), the pause menu (1) or the
// in game info menu (2)
static bool g_world_saving = false;
static bool g_saving_autosave = false;
static int g_saving_over = 0;
// UIScene_EndPoem's m_requestedLabel and m_bIgnoreInput
static std::atomic<int> g_endpoem_requested{-1};
static bool g_endpoem_ignore_input = false;
extern "C" int  mcle_game_level_changes(int *finished, int *stringId); // MCLEGameLoop.cpp
extern "C" int  mcle_game_wins(void);                // MCLEGameLoop.cpp
extern "C" int  mcle_game_respawns(void);            // MCLEGameLoop.cpp
extern "C" void mcle_end_poem_init(void);            // MCLEEndPoem.cpp
extern "C" int  mcle_end_poem_paragraph_count(void); // MCLEEndPoem.cpp
extern "C" const char *mcle_end_poem_paragraph(int index); // MCLEEndPoem.cpp
extern "C" void mcle_end_poem_input(unsigned int buttons, unsigned int prevButtons,
                                    void (*sendKey)(int iggyKeyCode, int down)); // MCLEEndPoem.cpp
extern "C" int mcle_game_exit_world(int save);
extern "C" int mcle_game_exit_world_done(void);

static void MCLESelectSaveSize(int saveIndex);
