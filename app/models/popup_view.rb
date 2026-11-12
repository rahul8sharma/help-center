# How many times one person has been shown a popup (see ViewTally).
class PopupView < ApplicationRecord
  include ViewTally

  belongs_to :popup
end
