# Harder distractors for existing hard questions (applied 2026-12-09 via bin/rails runner).
R = {
  64 => %w[25th\ floor 26th\ floor 30th\ floor], 65 => %w[30 31 34],
  66 => %w[1945 1948 1953], 77 => ["Grover Cleveland", "Samuel Wilkeson", "Joseph Ellicott"],
  80 => ["5 days", "11 days", "14 days"], 81 => ["About 4 million", "About 6 million", "About 12 million"],
  85 => %w[1820s 1860s 1880s], 103 => %w[1919 1936 1946], 114 => %w[185 198 212],
  117 => %w[1971 1974 1975], 124 => %w[2007-08 2008-09 2010-11], 135 => %w[1979 1981 1986],
}
R.each { |id, w| q = Question.find(id); q.update!(wrong_answers: w.map { |x| x.gsub("\\ ", " ") }) }
puts "updated #{R.size}"
