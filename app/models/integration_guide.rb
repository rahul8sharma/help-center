# The code on the Integration page, filled in with one project's URL, widget key and colour.
# Secrets are never put in the code: server snippets read them from environment variables
# (HELP_CENTER_IDENTITY_SECRET, HELP_CENTER_API_KEY), so copied code can't leak them.
class IntegrationGuide
  Endpoint = Data.define(:verb, :path, :summary, :curl)

  INSTALL = {
    "HTML" => <<~'CODE',
      <!-- On every page, just before </body> -->
      <script src="{{BASE_URL}}/widget/v1/loader.js" data-key="{{WIDGET_KEY}}" data-color="{{COLOR}}" async></script>
    CODE
    "React" => <<~'CODE',
      import { useEffect } from "react";

      // Render once, near the root of your app. `identity` comes from your server (see step 2).
      export function HelpCenterWidget({ identity }) {
        useEffect(() => {
          window.HelpCenter = window.HelpCenter || function () { (window.HelpCenter.q = window.HelpCenter.q || []).push(arguments); };
          if (identity) window.HelpCenter("identify", identity);
          if (document.getElementById("help-center-loader")) return;

          const script = document.createElement("script");
          script.id = "help-center-loader";
          script.src = "{{BASE_URL}}/widget/v1/loader.js";
          script.async = true;
          script.dataset.key = "{{WIDGET_KEY}}";
          script.dataset.color = "{{COLOR}}";
          document.body.appendChild(script);
        }, [identity]);

        return null;
      }
    CODE
    "Next.js" => <<~'CODE',
      // app/layout.js
      import Script from "next/script";

      export default function RootLayout({ children }) {
        return (
          <html lang="en">
            <body>
              {children}
              <Script src="{{BASE_URL}}/widget/v1/loader.js" data-key="{{WIDGET_KEY}}" data-color="{{COLOR}}" strategy="afterInteractive" />
            </body>
          </html>
        );
      }
    CODE
    "Vue" => <<~'CODE',
      // main.js, after app.mount("#app")
      const script = document.createElement("script");
      script.src = "{{BASE_URL}}/widget/v1/loader.js";
      script.async = true;
      script.dataset.key = "{{WIDGET_KEY}}";
      script.dataset.color = "{{COLOR}}";
      document.body.appendChild(script);
    CODE
    "Angular" => <<~'CODE',
      <!-- src/index.html, just before </body> -->
      <script src="{{BASE_URL}}/widget/v1/loader.js" data-key="{{WIDGET_KEY}}" data-color="{{COLOR}}" async></script>
    CODE
    "Rails" => <<~'CODE'
      <%# app/views/layouts/application.html.erb, just before </body> %>
      <%= javascript_include_tag "{{BASE_URL}}/widget/v1/loader.js", async: true,
            data: { key: "{{WIDGET_KEY}}", color: "{{COLOR}}" } %>
    CODE
  }.freeze

  IDENTIFY = <<~'CODE'.freeze
    <!-- Before the loader script, for signed-in users only -->
    <script>
      window.HelpCenter = window.HelpCenter || function () { (HelpCenter.q = HelpCenter.q || []).push(arguments) };
      HelpCenter("identify", {
        userId: "42",                 // your user's ID
        name: "Ada Lovelace",
        email: "ada@example.com",
        roles: ["exhibitor"],         // optional: role keys from the Roles tab
        userHash: "…"                 // computed on your server, see below
      });
    </script>
  CODE

  USER_HASH = {
    "Ruby" => <<~'CODE',
      require "openssl"

      def help_center_user_hash(user_id, roles = [])
        keys = roles.map { |role| role.to_s.strip.downcase }.reject(&:empty?).uniq.sort
        message = keys.empty? ? user_id.to_s : "#{user_id}|#{keys.join(",")}"
        OpenSSL::HMAC.hexdigest("SHA256", ENV.fetch("HELP_CENTER_IDENTITY_SECRET"), message)
      end
    CODE
    "Node.js" => <<~'CODE',
      const crypto = require("node:crypto");

      function helpCenterUserHash(userId, roles = []) {
        const keys = [...new Set(roles.map((role) => String(role).trim().toLowerCase()).filter(Boolean))].sort();
        const message = keys.length ? `${userId}|${keys.join(",")}` : String(userId);
        return crypto.createHmac("sha256", process.env.HELP_CENTER_IDENTITY_SECRET).update(message).digest("hex");
      }
    CODE
    "Python" => <<~'CODE',
      import hashlib
      import hmac
      import os

      def help_center_user_hash(user_id, roles=()):
          keys = sorted({str(role).strip().lower() for role in roles} - {""})
          message = f"{user_id}|{','.join(keys)}" if keys else str(user_id)
          secret = os.environ["HELP_CENTER_IDENTITY_SECRET"].encode()
          return hmac.new(secret, message.encode(), hashlib.sha256).hexdigest()
    CODE
    "PHP" => <<~'CODE',
      function help_center_user_hash(string $userId, array $roles = []): string
      {
          $keys = array_unique(array_filter(array_map(fn ($role) => strtolower(trim((string) $role)), $roles), 'strlen'));
          sort($keys, SORT_STRING);
          $message = $keys ? $userId . '|' . implode(',', $keys) : $userId;
          return hash_hmac('sha256', $message, getenv('HELP_CENTER_IDENTITY_SECRET'));
      }
    CODE
    "Java" => <<~'CODE',
      import java.nio.charset.StandardCharsets;
      import java.util.Collection;
      import java.util.HexFormat;
      import java.util.List;
      import java.util.Locale;
      import javax.crypto.Mac;
      import javax.crypto.spec.SecretKeySpec;

      public final class HelpCenter {
          public static String userHash(String userId, Collection<String> roles) throws Exception {
              List<String> keys = roles.stream().map(role -> role.trim().toLowerCase(Locale.ROOT))
                  .filter(role -> !role.isEmpty()).distinct().sorted().toList();
              String message = keys.isEmpty() ? userId : userId + "|" + String.join(",", keys);
              Mac mac = Mac.getInstance("HmacSHA256");
              byte[] secret = System.getenv("HELP_CENTER_IDENTITY_SECRET").getBytes(StandardCharsets.UTF_8);
              mac.init(new SecretKeySpec(secret, "HmacSHA256"));
              return HexFormat.of().formatHex(mac.doFinal(message.getBytes(StandardCharsets.UTF_8)));
          }
      }
    CODE
    "C#" => <<~'CODE',
      using System;
      using System.Collections.Generic;
      using System.Linq;
      using System.Security.Cryptography;
      using System.Text;

      public static class HelpCenter
      {
          public static string UserHash(string userId, IEnumerable<string> roles)
          {
              var keys = roles.Select(role => role.Trim().ToLowerInvariant()).Where(role => role.Length > 0)
                  .Distinct().OrderBy(role => role, StringComparer.Ordinal).ToList();
              var message = keys.Count == 0 ? userId : $"{userId}|{string.Join(",", keys)}";
              var secret = Encoding.UTF8.GetBytes(Environment.GetEnvironmentVariable("HELP_CENTER_IDENTITY_SECRET")!);
              return Convert.ToHexString(HMACSHA256.HashData(secret, Encoding.UTF8.GetBytes(message))).ToLowerInvariant();
          }
      }
    CODE
    "Go" => <<~'CODE'
      package helpcenter

      import (
      	"crypto/hmac"
      	"crypto/sha256"
      	"encoding/hex"
      	"os"
      	"sort"
      	"strings"
      )

      func UserHash(userID string, roles []string) string {
      	seen := map[string]bool{}
      	keys := []string{}
      	for _, role := range roles {
      		key := strings.ToLower(strings.TrimSpace(role))
      		if key != "" && !seen[key] {
      			seen[key] = true
      			keys = append(keys, key)
      		}
      	}
      	sort.Strings(keys)
      	message := userID
      	if len(keys) > 0 {
      		message = userID + "|" + strings.Join(keys, ",")
      	}
      	mac := hmac.New(sha256.New, []byte(os.Getenv("HELP_CENTER_IDENTITY_SECRET")))
      	mac.Write([]byte(message))
      	return hex.EncodeToString(mac.Sum(nil))
      }
    CODE
  }.freeze

  API = {
    "curl" => <<~'CODE',
      curl "{{BASE_URL}}/api/v1/articles/search?q=badges&roles=exhibitor" \
        -H "Authorization: Bearer $HELP_CENTER_API_KEY"
    CODE
    "JavaScript" => <<~'CODE',
      // Node.js 18+ (fetch is built in). Server-side only: the API key is secret.
      const url = new URL("{{BASE_URL}}/api/v1/articles/search");
      url.search = new URLSearchParams({ q: "badges", roles: "exhibitor" });

      const response = await fetch(url, {
        headers: { Authorization: `Bearer ${process.env.HELP_CENTER_API_KEY}` },
      });
      const body = await response.json();
      if (!response.ok) throw new Error(body.error.message);
      const articles = body.data;
    CODE
    "Python" => <<~'CODE',
      import os
      import requests

      response = requests.get(
          "{{BASE_URL}}/api/v1/articles/search",
          params={"q": "badges", "roles": "exhibitor"},
          headers={"Authorization": f"Bearer {os.environ['HELP_CENTER_API_KEY']}"},
          timeout=10,
      )
      response.raise_for_status()
      articles = response.json()["data"]
    CODE
    "Ruby" => <<~'CODE',
      require "json"
      require "net/http"

      uri = URI("{{BASE_URL}}/api/v1/articles/search")
      uri.query = URI.encode_www_form(q: "badges", roles: "exhibitor")
      request = Net::HTTP::Get.new(uri, "Authorization" => "Bearer #{ENV.fetch("HELP_CENTER_API_KEY")}")
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https") { |http| http.request(request) }
      articles = JSON.parse(response.body).fetch("data")
    CODE
    "PHP" => <<~'CODE',
      $ch = curl_init('{{BASE_URL}}/api/v1/articles/search?' . http_build_query(['q' => 'badges', 'roles' => 'exhibitor']));
      curl_setopt_array($ch, [
          CURLOPT_RETURNTRANSFER => true,
          CURLOPT_HTTPHEADER => ['Authorization: Bearer ' . getenv('HELP_CENTER_API_KEY')],
      ]);
      $articles = json_decode(curl_exec($ch), true)['data'];
      curl_close($ch);
    CODE
    "Java" => <<~'CODE',
      import java.net.URI;
      import java.net.http.HttpClient;
      import java.net.http.HttpRequest;
      import java.net.http.HttpResponse;

      HttpRequest request = HttpRequest.newBuilder(URI.create("{{BASE_URL}}/api/v1/articles/search?q=badges&roles=exhibitor"))
          .header("Authorization", "Bearer " + System.getenv("HELP_CENTER_API_KEY"))
          .build();
      HttpResponse<String> response = HttpClient.newHttpClient().send(request, HttpResponse.BodyHandlers.ofString());
      // response.body() is JSON: { "data": [ ...articles ] }
    CODE
    "C#" => <<~'CODE',
      using System.Net.Http.Headers;

      using var client = new HttpClient { BaseAddress = new Uri("{{BASE_URL}}/") };
      client.DefaultRequestHeaders.Authorization =
          new AuthenticationHeaderValue("Bearer", Environment.GetEnvironmentVariable("HELP_CENTER_API_KEY"));
      var json = await client.GetStringAsync("api/v1/articles/search?q=badges&roles=exhibitor");
      // json is { "data": [ ...articles ] }
    CODE
    "Go" => <<~'CODE'
      req, err := http.NewRequest("GET", "{{BASE_URL}}/api/v1/articles/search?q=badges&roles=exhibitor", nil)
      if err != nil {
      	log.Fatal(err)
      }
      req.Header.Set("Authorization", "Bearer "+os.Getenv("HELP_CENTER_API_KEY"))
      resp, err := http.DefaultClient.Do(req)
      if err != nil {
      	log.Fatal(err)
      }
      defer resp.Body.Close()
      var result struct {
      	Data []map[string]any `json:"data"`
      }
      if err := json.NewDecoder(resp.Body).Decode(&result); err != nil {
      	log.Fatal(err)
      }
    CODE
  }.freeze

  AUTH = %(-H "Authorization: Bearer $HELP_CENTER_API_KEY").freeze
  JSON_BODY = %(-H "Content-Type: application/json").freeze

  ENDPOINTS = [
    [ "GET", "/api/v1/project", "The project this API key belongs to. A quick way to check a key works.", "" ],
    [ "GET", "/api/v1/collections", "Every collection, in the widget's order, with its count of published articles.", "" ],
    [ "GET", "/api/v1/articles", "A page of articles. Filters: status (draft, published, archived or all; default published), collection (a collection id), roles (only what those roles may see). Paging: page, per_page (up to 100).", "?collection=getting-started&per_page=50" ],
    [ "GET", "/api/v1/articles/:id", "One article, any status, with body_html and body_text.", "" ],
    [ "GET", "/api/v1/articles/search", "Up to 10 published articles for q, best first: the same search as the bot. Pass roles to include articles for those roles.", "?q=badges&roles=exhibitor" ],
    [ "POST", "/api/v1/contact_requests", "A \"contact the team\" message, emailed to the support address.", %( #{JSON_BODY} -d '{"contact_request":{"name":"Ada","email":"ada@example.com","message":"Where is my order?"}}') ],
    [ "GET", "/api/v1/popups", "A page of popups, newest first, with how many people have seen each.", "" ],
    [ "GET", "/api/v1/popups/:id", "One popup.", "" ],
    [ "POST", "/api/v1/popups", "A new popup. Fields: title, body (HTML), footer_text, link_url, link_label, audience (everyone or restricted), roles (role keys), frequency (once, limited or always), max_views, starts_at, ends_at, active.", %( #{JSON_BODY} -d '{"popup":{"title":"Show closes at 5pm","body":"<p>Pack up by 7pm.</p>","frequency":"once","active":true}}') ],
    [ "PATCH", "/api/v1/popups/:id", "Changes a popup. Send only the fields to change; {\"active\": false} switches it off.", %( #{JSON_BODY} -d '{"popup":{"active":false}}') ],
    [ "DELETE", "/api/v1/popups/:id", "Deletes a popup.", "" ],
    [ "GET", "/api/v1/nps_surveys", "A page of NPS surveys, newest first, each with its results: nps, responses, people_shown, response_rate and the group counts.", "" ],
    [ "GET", "/api/v1/nps_surveys/:id", "One NPS survey with its results.", "" ],
    [ "GET", "/api/v1/nps_surveys/:nps_survey_id/responses", "A page of a survey's answers, newest first. Filters: group (detractor, passive or promoter), comments=1 (only answers with a comment).", "?group=detractor&comments=1" ],
    [ "GET", "/api/v1/contacts", "A page of contacts (the people emails go to), most recently seen first. Filters: user_id, email.", "?email=ada@example.com" ],
    [ "GET", "/api/v1/contacts/:id", "One contact.", "" ],
    [ "POST", "/api/v1/contacts", "Adds a contact, or updates the one with this user_id. Fields: user_id (required), name, email, roles (role keys), unsubscribed (true or false).", %( #{JSON_BODY} -d '{"contact":{"user_id":"42","name":"Ada Lovelace","email":"ada@example.com","roles":["exhibitor"]}}') ],
    [ "PATCH", "/api/v1/contacts/:id", "Changes a contact. Send only the fields to change; {\"unsubscribed\": true} stops their emails.", %( #{JSON_BODY} -d '{"contact":{"unsubscribed":true}}') ],
    [ "DELETE", "/api/v1/contacts/:id", "Deletes a contact. Their site adds them again the next time it identifies them.", "" ]
  ].freeze

  attr_reader :project, :base_url

  def initialize(project:, base_url:)
    @project = project
    @base_url = base_url
  end

  def install = fill(INSTALL)

  def identify = IDENTIFY

  def user_hash = USER_HASH

  def api = fill(API)

  def endpoints
    ENDPOINTS.map do |verb, path, summary, extra|
      url = "#{base_url}#{path.gsub(/:\w+/, "ID")}"
      query, flags = extra.start_with?("?") ? [ extra, "" ] : [ "", extra ]
      curl = %(curl#{" -X #{verb}" unless verb == "GET"} "#{url}#{query}" #{AUTH}#{flags})
      Endpoint.new(verb:, path:, summary:, curl:)
    end
  end

  private

  def fill(snippets)
    snippets.transform_values do |code|
      code.gsub("{{BASE_URL}}", base_url).gsub("{{WIDGET_KEY}}", project.widget_key).gsub("{{COLOR}}", project.brand_color)
    end
  end
end
