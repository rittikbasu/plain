import Foundation

/// Offline, single-URL cleanup. A nil result always means "paste the original".
enum Links {
    // Parameter references: ClearURLs Rules, Neat URL and AdGuard URL Tracking.
    // Exact names only. In particular, don't match arbitrary utm_*, ref, source,
    // campaign, id, q, t, or affiliate/product fields across the web.
    static let tracking = words("""
        utm_source utm_medium utm_campaign utm_term utm_content utm_id utm_source_platform
        utm_creative_format utm_marketing_tactic utm_campaign_id utm_campaign_name utm_campaignid
        utm_ad utm_adgroup utm_adset utm_adgroupid utm_adid utm_creative utm_keyword
        utm_referrer utm_channel utm_cid utm_brand utm_social utm_social-type utm_newsletterid
        utm_emailid utm_source_code utm_place utm_reader utm_emcid utm_emmid utm_siteid
        utm_journey_id utm_prid utm_wave utm_lob utm_viz_id utm_pubreferrer utm_roistat
        gclid dclid gclsrc gbraid wbraid gad_source gad_campaignid srsltid _ga _gl
        fbclid fbadid fb_action_types fb_action_ids fb_ref fb_source
        msclkid twclid ttclid yclid ysclid _openstat ym_tracking_id __twitter_impression
        tgclid pjclid loclid iclid clckid adsterra_clid aiad_clid rb_clickid
        mt_click_id external_click_id unicorn_click_id irclickid irgwc cjevent
        mc_cid mc_eid mc_tc ml_subscriber_hash vero_conv vero_id
        oly_anon_id oly_enc_id _hsenc _hsmi __hsfp __hssc __hstc hsctatracking
        hsa_acc hsa_ad hsa_cam hsa_grp hsa_kw hsa_la hsa_mt hsa_net hsa_ol hsa_src hsa_tgt hsa_ver
        mtm_campaign mtm_cid mtm_content mtm_group mtm_keyword mtm_medium mtm_placement mtm_source
        pk_campaign pk_medium pk_source pk_keyword pk_content pk_vid
        itm_campaign itm_content itm_medium itm_source itm_term
        at_campaign at_campaign_type at_creation at_emailtype at_link_id at_link_origin
        at_link_type at_medium at_ptr_name at_recipient_id at_recipient_list at_send_date
        hmb_campaign hmb_medium hmb_source dpg_source dpg_campaign dpg_medium dpg_content
        sc_campaign sc_channel sc_content sc_country sc_geo sc_medium sc_outcome sc_cid
        wt_mc wt_zmc wt_mc_o wt.mc_ev wt.mc_id wt.srch
        bsft_clkid bsft_eid bsft_mid bsft_uid bsft_aaid bsft_ek
        elqtrackid elqcampaignid elqtrack spjobid spmailingid spreportid spuserid
        adobe_mc_ref adobe_mc_sdid _sgm_campaign _sgm_source _sgm_action _sgm_term
        adjust_adgroup adjust_campaign adjust_creative adjust_tracker
        af_click_lookback af_adset af_ad ir_campaignid ir_adid ir_partnerid
        adsterra_placement_id analytics_trace_id tw_profile_id tw_source tw_medium
        """)

    private static func words(_ list: String) -> Set<String> {
        Set(list.split(whereSeparator: { $0.isWhitespace }).map(String.init))
    }

    private static let protectedKeys = words("""
        sig signature signed sign hash hmac jwt auth authorization bearer token access_token
        refresh_token id_token client_secret client_id key api_key apikey code state nonce
        password passcode otp redirect_uri redirect_url return_url callback oauth_signature
        response_type code_challenge code_verifier samlrequest samlresponse relaystate
        expires expiry exp policy key-pair-id checksum digest secret session sessionid
        ticket proof challenge payment_intent payment_intent_client_secret payment_method
        resourcekey authkey x-signature signatureversion awsaccesskeyid googleaccessid
        hdnts hdnea __token__ __gda__ se spkey sso sso_signature oauth_verifier
        redirect return_to continue next destination saml_request saml_response
        client_secret_key authuser clientsecret accesskey secretkey accesskeyid
        passphrase passkey otp_code challenge_method assertion state_token csrf xsrf
        idtoken reset_key returnurl redirecturl login_hint session_state
        access_key_id __cf_chl_tk __cf_chl_rt_tk
        """)

    private static let protectedPaths = words("""
        auth authorize oauth oauth2 login signin sign-in sso saml callback verify verification
        activate activation reset reset-password password password-reset recover magic-link
        invite invitations invitation confirm confirmation pay payment payments checkout billing
        purchase order orders validate register-device 2fa mfa passkey challenge authenticate
        unsubscribe optout opt-out redeem wallet api register signup sign-up link-login
        """)

    // A short name only has meaning on a specific host, sometimes only on one route.
    private static func siteFields(host: String, path: String) -> [String] {
        switch host {
        case "youtu.be", "youtube.com", "www.youtube.com", "m.youtube.com", "music.youtube.com":
            guard host == "youtu.be" || path == "/watch" || path.hasPrefix("/shorts/") ||
                  path.hasPrefix("/live/") || path == "/playlist" else { return [] }
            return ["si", "ab_channel", "feature", "attr_tag"]
        case "open.spotify.com":
            return ["si", "dlsi", "sp_cid"]
        case "instagram.com", "www.instagram.com", "m.instagram.com":
            return ["igsh", "igshid", "igsi"]
        case "x.com", "www.x.com", "twitter.com", "www.twitter.com", "mobile.twitter.com":
            let parts = path.split(separator: "/")
            guard parts.count >= 3, parts[1] == "status", parts[2].allSatisfy({ $0.isNumber }) else { return [] }
            return ["s", "t", "cxt", "ref_src", "ref_url"]
        case "www.facebook.com", "facebook.com", "m.facebook.com", "web.facebook.com", "fb.watch":
            return ["mibextid", "rdid", "extid", "__tn__", "comment_tracking", "refsrc", "sfnsn", "wtsid"]
        case "www.tiktok.com", "tiktok.com", "m.tiktok.com":
            guard path.hasPrefix("/@"), path.contains("/video/") || path.contains("/photo/") else { return [] }
            return ["_t", "_r", "_d", "tt_from", "ug_btm", "share_iid", "share_link_id",
                    "share_app_id", "share_app_name", "share_region", "share_author_id",
                    "sender_device", "sender_web_id", "is_copy_url", "is_from_webapp",
                    "social_share_type", "referer_video_id", "trackParams"]
        case "linkedin.com", "www.linkedin.com":
            guard ["/posts/", "/feed/update/", "/in/", "/company/", "/jobs/view/", "/pulse/"]
                .contains(where: path.hasPrefix) else { return [] }
            return ["trk", "trkEmail", "trkCampaign", "trackingId", "lipi", "licu", "refId"]
        case "reddit.com", "www.reddit.com", "old.reddit.com", "new.reddit.com":
            guard path.contains("/comments/") else { return [] }
            return ["share_id", "correlation_id", "ref_campaign", "ref_source", "post_index",
                    "post_fullname", "entry_point", "rdt", "_branch_match_id", "_branch_referrer"]
        case "amazon.com", "www.amazon.com", "www.amazon.in", "amazon.in", "www.amazon.co.uk",
             "www.amazon.de", "www.amazon.ca", "www.amazon.fr", "www.amazon.co.jp", "www.amazon.com.au":
            guard path.contains("/dp/") || path.contains("/gp/product/") else { return [] }
            return ["pf_rd_p", "pf_rd_r", "pf_rd_m", "pf_rd_s", "pf_rd_t", "pf_rd_i",
                    "pd_rd_w", "pd_rd_wg", "pd_rd_r", "pd_rd_i", "refRID", "dib", "dib_tag"]
        case "imdb.com", "www.imdb.com", "m.imdb.com":
            return ["ref_", "pf_rd_p", "pf_rd_r"]
        case "www.ebay.com", "www.ebay.co.uk", "www.ebay.de":
            return path.hasPrefix("/itm/") ? ["_trkparms", "_trksid"] : []
        case "www.etsy.com", "etsy.com":
            return path.hasPrefix("/listing/") ? ["click_key", "click_sum", "organic_search_click"] : []
        case "www.twitch.tv", "twitch.tv":
            return ["tt_content", "tt_medium"]
        case "www.snapchat.com", "snapchat.com":
            return ["sc_referrer", "sc_ua"]
        default: return []
        }
    }

    private static func protected(_ name: String) -> Bool {
        protectedKeys.contains(name) || name.hasPrefix("x-amz-") || name.hasPrefix("x-goog-") ||
        name.hasPrefix("oauth_") || name.hasSuffix("signature") || name.hasSuffix("token") ||
        name.hasSuffix("_sig") || name.hasSuffix("_secret") || name.hasSuffix("_key")
    }

    static func cleaned(_ input: String) -> String? {
        guard input.utf8.count <= 32_768, input.utf8.contains(UInt8(ascii: "?")) else { return nil }
        return filter(input, wrapped: false)
    }

    // Wrapped destinations can be valid without needing any further edits.
    // Return nil for inputs that must never be rewritten, even inside a wrapper.
    private static func filter(_ input: String, wrapped: Bool) -> String? {
        guard !input.utf8.contains(UInt8(ascii: "\\")),
              let url = URLComponents(string: input, encodingInvalidCharacters: false),
              let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
              url.user == nil, url.password == nil, url.port == nil,
              let authority = url.percentEncodedHost, !authority.utf8.contains(UInt8(ascii: "%")) else { return nil }

        let host = authority.lowercased()
        guard host.contains("."), !host.hasPrefix("."), host.last?.isLetter == true,
              host.range(of: "..", options: .literal) == nil,
              !host.hasSuffix(".local"), !host.hasSuffix(".internal"),
              !host.hasSuffix(".localhost"), !host.hasSuffix(".test"), !host.hasSuffix(".lan"),
              !url.path.lowercased().split(separator: "/").contains(where: { protectedPaths.contains(String($0)) }),
              !["accounts.google.com", "login.microsoftonline.com", "appleid.apple.com",
                "checkout.stripe.com", "buy.stripe.com", "paypal.me", "www.paypal.com"].contains(host)
        else { return nil }
        let end = input.utf8.firstIndex(of: UInt8(ascii: "#")) ?? input.endIndex
        if end < input.endIndex {
            guard let fragment = input[end...].removingPercentEncoding,
                  !fragment.contains("="), !fragment.contains("?") else { return nil }
        }
        guard let mark = input.utf8[..<end].firstIndex(of: UInt8(ascii: "?")) else { return wrapped ? input : nil }
        let query = input[input.index(after: mark)..<end]
        guard !query.isEmpty, !query.utf8.contains(UInt8(ascii: "?")),
              !query.utf8.contains(UInt8(ascii: ";")) else { return nil }
        let fields = query.split(separator: "&", maxSplits: 128, omittingEmptySubsequences: false)
        guard fields.count <= 128 else { return nil }
        if (host == "www.google.com" || host == "google.com") && url.path == "/url" {
            // One explicit, unambiguous destination only. Never fetch, recurse
            // through chains, or unwrap a signed or credential-bearing URL.
            guard !wrapped, scheme == "https", fields.count == 1, end == input.endIndex,
                  let eq = query.firstIndex(of: "="), ["url", "q"].contains(String(query[..<eq])),
                  !query.contains("+"), query[query.index(after: eq)...].lowercased().hasPrefix("https%3a%2f%2f"),
                  let target = query[query.index(after: eq)...].removingPercentEncoding,
                  target.hasPrefix("https://"), target.utf8.allSatisfy({ $0 < 128 }),
                  !target.contains("%25") else { return nil }
            return filter(target, wrapped: true)
        }

        let site = siteFields(host: host, path: url.percentEncodedPath)
        var kept: [Substring] = []
        for field in fields {
            let raw = field[..<(field.utf8.firstIndex(of: UInt8(ascii: "=")) ?? field.endIndex)]
            guard !raw.isEmpty else { return nil }
            let decoded: String
            if raw.utf8.contains(UInt8(ascii: "%")) {
                guard let name = raw.removingPercentEncoding, !name.utf8.contains(UInt8(ascii: "%")) else { return nil }
                decoded = name
            } else {
                decoded = String(raw)
            }
            guard !decoded.utf8.contains(UInt8(ascii: "[")) else { return nil }
            let key = decoded.lowercased()
            // Apply exact site rules first. Etsy's click_key is a known tracking
            // field, while an unknown *_key could be an access credential.
            if site.contains(decoded) { continue }
            guard !protected(key) else { return nil }
            if !tracking.contains(key) { kept.append(field) }
        }
        guard kept.count < fields.count else { return wrapped ? input : nil }
        // Retain exact percent escapes, ordering, repeated keys, + signs and anchors.
        let tail = kept.isEmpty ? "" : "?" + kept.joined(separator: "&")
        return String(input[..<mark]) + tail + input[end...]
    }
}
