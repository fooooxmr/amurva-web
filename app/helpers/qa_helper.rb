# frozen_string_literal: true

# View helpers for the QA test kit. Visibility logic lives here so templates
# can stay readable; controllers stay in charge of authorisation.
module QaHelper
  def qa_tools_enabled?
    Rails.application.config.x.qa_tools_enabled
  end

  def qa_mode?
    qa_tools_enabled? && cookies[Qa::SessionsController::COOKIE] == "1"
  end
end
