import { application } from "./application"

import ChatController from "./chat_controller"
application.register("chat", ChatController)

import MatchingController from "./matching_controller"
application.register("matching", MatchingController)

import CharCounterController from "./char_counter_controller"
application.register("char-counter", CharCounterController)

import ModalController from "./modal_controller"
application.register("modal", ModalController)

import IcebreakersController from "./icebreakers_controller"
application.register("icebreakers", IcebreakersController)

import ToastController from "./toast_controller"
application.register("toast", ToastController)

import MatchingListenerController from "./matching_listener_controller"
application.register("matching-listener", MatchingListenerController)

import TabNotificationsController from "./tab_notifications_controller"
application.register("tab-notifications", TabNotificationsController)

import MoodQuoteController from "./mood_quote_controller"
application.register("mood-quote", MoodQuoteController)

import PresenceHeartbeatController from "./presence_heartbeat_controller"
application.register("presence-heartbeat", PresenceHeartbeatController)

import ConsentBannerController from "./consent_banner_controller"
application.register("consent-banner", ConsentBannerController)

import MoodPreviewController from "./mood_preview_controller"
application.register("mood-preview", MoodPreviewController)

import AutoSaveController from "./auto_save_controller"
application.register("auto-save", AutoSaveController)

import MessageController from "./message_controller"
application.register("message", MessageController)

import BloomGameController from "./bloom_game_controller"
application.register("bloom-game", BloomGameController)
