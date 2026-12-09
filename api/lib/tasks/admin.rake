namespace :admin do
  desc "Create or update an admin: bin/rails admin:create EMAIL=you@example.com ADMIN_PASSWORD='at least 10 chars'"
  task create: :environment do
    email = ENV.fetch("EMAIL") { abort "Set EMAIL=..." }
    password = ENV.fetch("ADMIN_PASSWORD") { abort "Set ADMIN_PASSWORD=... (10+ characters)" }
    admin = AdminUser.find_or_initialize_by(email: email.strip.downcase)
    admin.password = password
    admin.save!
    puts "Admin #{admin.email} saved."
  end
end
