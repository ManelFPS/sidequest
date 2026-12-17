# The site's default title, description and share image (config/meta.yml), see MetaTagsHelper.
DEFAULT_META = YAML.load_file(Rails.root.join("config/meta.yml")).freeze
