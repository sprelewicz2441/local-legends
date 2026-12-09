# Serves the React single-page app for every non-API HTML route (e.g. /buffalo/play/ABCD).
# index.html lives in api/spa/ (not public/) so it is never cached; the hashed assets it points
# to are served from public/assets with a long cache.
class StaticController < ActionController::API
  def index
    file = Rails.root.join("spa/index.html")
    if file.exist?
      response.headers["Cache-Control"] = "no-cache"
      send_file file, type: "text/html", disposition: "inline"
    else
      render plain: "Frontend not built. In development, open the Vite server (npm run dev) on port 5173.", status: :not_found
    end
  end
end
