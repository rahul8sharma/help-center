# Development data: an admin and the OneView help center. Safe to run again.

admin = User.find_or_create_by!(email_address: ENV.fetch("SEED_ADMIN_EMAIL", "admin@example.com")) do |user|
  user.name = "Admin"
  user.role = :admin
  user.password = ENV.fetch("SEED_ADMIN_PASSWORD", "password")
end

oneview = Project.find_or_create_by!(slug: "oneview") do |project|
  project.name = "OneView"
  project.description = "Everything you need to run your exhibition in the OneView portal."
  project.brand_color = "#0f766e"
  project.support_email = "support@example.com"
  project.allowed_origins = %w[http://localhost:3101 http://localhost:5000]
  project.published = true
end

collections = [
  { slug: "ordering", name: "Ordering", icon: "🛒", description: "Shop for services, manage your cart and track orders." },
  { slug: "shipping", name: "Shipping & documents", icon: "🚚", description: "Bills of lading and getting your freight to the show." },
  { slug: "your-team", name: "Your team", icon: "👥", description: "Invite colleagues and share files with them." }
].to_h do |attributes|
  collection = oneview.collections.find_or_create_by!(slug: attributes[:slug]) do |record|
    record.assign_attributes(attributes.except(:slug))
  end
  [ attributes[:slug], collection ]
end

articles = [
  {
    collection: "ordering", title: "Browsing the shop", pages: "/v2/shop*",
    summary: "Find furniture, electrics, graphics and other services for your stand.",
    body: "<p>Open <strong>Shop</strong> from the menu to see every service your show offers. Use the categories on the left or the search box to narrow the list.</p><p>Prices shown include the early-bird discount until the deadline on the show page.</p>"
  },
  {
    collection: "ordering", title: "Adding items to your cart", pages: "/v2/shop*\n/v2/cart*",
    summary: "Pick quantities and options, then review everything in your cart.",
    body: "<p>On any product, choose the options and quantity, then press <strong>Add to cart</strong>. The cart icon shows how many items are waiting.</p><p>You can change quantities or remove items from the cart page at any time before checkout.</p>"
  },
  {
    collection: "ordering", title: "Checking out and paying", pages: "/v2/cart*",
    summary: "Pay by card or request an invoice for your order.",
    body: "<p>From your cart, press <strong>Checkout</strong>. Confirm the billing contact, then pay by card or choose <em>Invoice me</em> if your company is set up for invoicing.</p><p>You get an order confirmation email as soon as payment succeeds.</p>"
  },
  {
    collection: "ordering", title: "Tracking your orders", pages: "/v2/orders*",
    summary: "See the status of every order and download invoices.",
    body: "<p>The <strong>Orders</strong> page lists every order with its status: placed, confirmed, delivered or cancelled.</p><p>Open an order to download its invoice or contact the team about it.</p>"
  },
  {
    collection: "shipping", title: "Downloading your bill of lading", pages: "/v2/bill_of_lading*\n/v2/orders*",
    summary: "Get the bill of lading for inbound freight as a PDF.",
    body: "<p>Go to <strong>Bill of Lading</strong> in the menu, fill in the shipper, carrier and number of pieces, then press <strong>Download PDF</strong>.</p><p>Print two copies: one for the driver and one to attach to your freight.</p>"
  },
  {
    collection: "shipping", title: "Shipping freight to the show", pages: "/v2/bill_of_lading*",
    summary: "Advance warehouse or direct to show: which to choose and the deadlines.",
    body: "<p>Ship to the <strong>advance warehouse</strong> to have freight waiting at your stand when you arrive, or <strong>direct to show</strong> during move-in.</p><p>Every shipment needs a bill of lading and labels with your stand number.</p>"
  },
  {
    collection: "your-team", title: "Inviting team members", pages: "/v2/team*",
    summary: "Give colleagues their own login to your company's portal.",
    body: "<p>Open <strong>Team</strong> and press <strong>Invite</strong>. Enter their email address and choose a role. They receive an email with a link to set their password.</p>"
  },
  {
    collection: "your-team", title: "Sharing files with your team", pages: "/v2/file_sharing*",
    summary: "Upload stand graphics and documents your whole team can see.",
    body: "<p>Use <strong>File Sharing</strong> to upload graphics, floor plans and documents. Everyone on your team can download them; only the uploader and admins can delete them.</p><p>Files up to 50 MB are accepted.</p>"
  }
]

articles.each_with_index do |attributes, position|
  slug = attributes[:title].parameterize
  article = oneview.articles.find_or_initialize_by(slug: slug)
  next if article.persisted?

  article.assign_attributes(
    title: attributes[:title], summary: attributes[:summary], body: attributes[:body],
    collection: collections.fetch(attributes[:collection]), author: admin, position: position, page_paths: attributes[:pages]
  )
  article.save!
  Articles::Publish.call(article: article)
end

puts <<~TEXT
  Seeded.
    Admin:        #{admin.email_address} (password: #{ENV.fetch("SEED_ADMIN_PASSWORD", "password")} unless you changed it)
    Help center:  http://localhost:3100/#{oneview.slug}
    Widget key:   #{oneview.widget_key}
    Widget demo:  bundle exec puma -p 3101 script/widget_demo/config.ru, then http://localhost:3101/?key=#{oneview.widget_key}&color=#{CGI.escape(oneview.brand_color)}
TEXT
