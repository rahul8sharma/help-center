module EmailDeliveries
  # The 1x1 image at the bottom of an email: loading it counts an open. Approximate, as with
  # every email tool: some apps block images, and Apple Mail loads them before anyone reads.
  class OpensController < BaseController
    PIXEL = Base64.decode64("R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7").freeze

    def show
      @delivery.record_open!
      response.headers["Cache-Control"] = "no-store"
      send_data PIXEL, type: "image/gif", disposition: "inline"
    end
  end
end
