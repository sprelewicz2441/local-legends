City.find_or_create_by!(slug: "buffalo") do |c|
  c.name = "Buffalo, NY"
  c.theme = { "primary" => "#2f6bff", "accent" => "#ff3b4e", "deep" => "#0a1230", "highlight" => "#ffc83d" }
end

[
  %w[bills Bills trophy sports], %w[sabres Sabres trophy sports], %w[bandits Bandits trophy sports],
  %w[college College\ sports trophy sports], %w[history History column history], %w[food Food fork food],
  %w[landmarks Landmarks pin landmarks], %w[culture Culture mask culture]
].each do |slug, name, icon, group|
  Topic.find_or_create_by!(slug: slug) { |t| t.name = name; t.icon = icon; t.category_group = group }
end
