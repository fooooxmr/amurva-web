# frozen_string_literal: true

module Moderation
  # Loads curated stop-word categories from config/moderation/*.yml.
  # Production may append entries via credentials (:moderation, :stop_words).
  class StopWordList
    CATEGORY_FILES = %w[csam_slang threats extremism scam_patterns].freeze

    class << self
      def categories
        @categories ||= build_categories
      end

      def reload!
        @categories = nil
        categories
      end

      private

      def build_categories
        merged = CATEGORY_FILES.index_with { |name| empty_category }

        config_dir = Rails.root.join("config/moderation")
        CATEGORY_FILES.each do |name|
          path = config_dir.join("#{name}.yml")
          merged[name] = merge_category(merged[name], load_yaml(path)) if path.exist?
        end

        credential_extra = Rails.application.credentials.dig(:moderation, :stop_words)
        if credential_extra.is_a?(Hash)
          credential_extra.each do |name, data|
            key = name.to_s
            next unless merged.key?(key)

            merged[key] = merge_category(merged[key], data)
          end
        end

        merged
      end

      def empty_category
        { "phrases" => [], "patterns" => [] }
      end

      def load_yaml(path)
        YAML.safe_load(path.read(encoding: "UTF-8"), permitted_classes: [], aliases: false) || {}
      rescue Psych::SyntaxError => e
        Rails.logger.error("[StopWordList] #{path}: #{e.message}")
        {}
      end

      def merge_category(base, extra)
        extra = extra.transform_keys(&:to_s)
        {
          "phrases" => (base["phrases"] + Array(extra["phrases"])).map(&:to_s).reject(&:blank?).uniq,
          "patterns" => (base["patterns"] + Array(extra["patterns"])).map(&:to_s).reject(&:blank?).uniq
        }
      end
    end
  end
end
