import { application } from "./application"

import ChatController from "./chat_controller"
application.register("chat", ChatController)

import MatchingController from "./matching_controller"
application.register("matching", MatchingController)
