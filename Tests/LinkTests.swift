import Foundation

func verifyLinks(_ check: (Bool, String) -> Void) {
    func expect(_ input: String, _ expected: String?) {
        let result = Links.cleaned(input)
        check(result?.utf8.elementsEqual((expected ?? "").utf8) ?? (expected == nil), "unexpected rewrite: " + input)
        if let result { check(Links.cleaned(result) == nil, "not idempotent: " + result) }
    }

    // A shipped rule should match exactly, without corrupting a similarly named field.
    let base = "https://example.org/page"
    for key in Links.tracking {
        expect(base + "?\(key)=value&keep=1#top", base + "?keep=1#top")
        expect(base + "?user_\(key)=x", nil)
    }

    let sites = [
        ("youtu.be/abc", "si ab_channel feature attr_tag"),
        ("www.youtube.com/watch", "si"),
        ("music.youtube.com/playlist", "si"),
        ("open.spotify.com/album/test", "si dlsi sp_cid"),
        ("instagram.com/p/demo", "igsh igshid igsi"),
        ("x.com/person/status/123", "s t cxt ref_src ref_url"),
        ("mobile.twitter.com/person/status/123/photo/1", "s t"),
        ("www.facebook.com/share/p/demo/", "mibextid rdid extid __tn__ comment_tracking refsrc sfnsn wtsid"),
        ("www.tiktok.com/@demo/video/123", "_t _r _d tt_from ug_btm share_iid share_link_id share_app_id share_app_name share_region share_author_id sender_device sender_web_id is_copy_url is_from_webapp social_share_type referer_video_id trackParams"),
        ("m.tiktok.com/@demo/photo/123", "_t _r"),
        ("www.linkedin.com/posts/test", "trk trkEmail trkCampaign trackingId lipi licu refId"),
        ("www.reddit.com/r/swift/comments/demo/", "share_id correlation_id ref_campaign ref_source post_index post_fullname entry_point rdt _branch_match_id _branch_referrer"),
        ("www.amazon.in/product/dp/123", "pf_rd_p pf_rd_r pf_rd_m pf_rd_s pf_rd_t pf_rd_i pd_rd_w pd_rd_wg pd_rd_r pd_rd_i refRID dib dib_tag"),
        ("www.imdb.com/title/tt123", "ref_ pf_rd_p pf_rd_r"),
        ("www.ebay.com/itm/demo", "_trkparms _trksid"),
        ("www.etsy.com/listing/123", "click_key click_sum organic_search_click"),
        ("www.twitch.tv/demo", "tt_content tt_medium"),
        ("www.snapchat.com/demo", "sc_referrer sc_ua")
    ]
    for (route, keys) in sites {
        for k in keys.split(separator: " ") {
            expect("https://\(route)?\(k)=sample&view=grid", "https://\(route)?view=grid")
            expect(base + "?\(k)=sample", nil)
        }
    }

    expect("https://youtu.be/abc?si=id&t=42&list=PL123&index=4", "https://youtu.be/abc?t=42&list=PL123&index=4")
    expect("https://www.amazon.in/dp/1?tag=abc&th=1&psc=1&smid=123&pf_rd_p=id", "https://www.amazon.in/dp/1?tag=abc&th=1&psc=1&smid=123")
    expect("https://example.org/?gad_source=1&gad_campaignid=123&gclid=test", "https://example.org/")
    expect(base + "?a=%2f%2B&%75tm_source=a&b=x+y&a=2&fbclid=abc&flag&x=#frag", base + "?a=%2f%2B&b=x+y&a=2&flag&x=#frag")
    expect(base + "?x=utm_source%3Dx%26gclid%3D2&fbclid=1", base + "?x=utm_source%3Dx%26gclid%3D2")
    expect(base + "?utm_medium=email&utm_medium=email&keep=a=b=c", base + "?keep=a=b=c")
    expect(base + "?utm_source=x&ref=doc&source=web&campaign=abc&lang=en&feature=1", base + "?ref=doc&source=web&campaign=abc&lang=en&feature=1")

    let wrapper = "https://www.google.com/url?q="
    let target = "https%3A%2F%2Fexample.org%2Fpage"
    expect(wrapper + target, base)
    expect(wrapper + target + "%3Fa%3D1%252B2%26utm_source%3Dtest%23section", base + "?a=1%2B2#section")
    for suffix in [target + "&q=" + target, target + "&sa=t", target + "#outer",
                   target + "%3Fsignature%3Dsig", target + "%2Fcheckout", target + "%3Ftoken%3Dsecret",
                   "https%3A%2F%2Fwww.google.com%2Furl%3Fq%3D" + target,
                   "https%3A%2F%2Fuser%40example.org", "https%3A%2F%2Flocalhost%2Fa",
                   "javascript%3Aalert%281%29", "http%3A%2F%2Fexample.org", "https://example.org/"] {
        expect(wrapper + suffix, nil)
    }

    for key in ["sig", "Signature", "X-Amz-Credential", "X-Goog-Algorithm", "Policy",
                "Key-Pair-Id", "expires", "haSh", "auth", "api_key", "access_token", "state",
                "code", "redirect_uri", "otp", "hmac", "SAMLResponse", "nonce", "%73ig",
                "sessionid", "secure_token", "download_key", "payment_intent_client_secret"] {
        expect(base + "?utm_source=x&\(key)=opaque", nil)
        expect(base + "?\(key)=opaque&fbclid=x", nil)
    }
    for path in ["/oauth/authorize", "/pay/1", "/reset-password", "/invite", "/checkout/payment",
                 "/login", "/%61uth", "/unsubscribe", "/api/data", "/magic-link", "/verify"] {
        expect("https://example.org" + path + "?utm_campaign=a", nil)
    }
    expect("https://www.google.com/url?url=" + target + "%3Fgclid%3Dtest", base)
    expect("https://example.org/?a=1&utm_term=x&a=2&gad_source=y&b=&a=%20#x", "https://example.org/?a=1&a=2&b=&a=%20#x")
    for s in ["https://www.youtube.com/results?si=keep", "https://www.linkedin.com/search/?trk=x",
              "https://www.tiktok.com/search?_t=x", "https://youtube.com.evil.org/watch?si=a",
              "https://drive.google.com/file/d/example/view?resourcekey=abc&utm_medium=email",
              "https://example.org/download?sv=1&se=tomorrow&sig=opaque&gclid=1",
              "https://example.org/%70ay?utm_source=example", "https://example.org/?utm_campaign=test&%2573ig=abc",
              "https://example.org/?redirect_uri=https%3A%2F%2Fexample.org&fbclid=xyz",
              "https://example.org/path?utm_source=x#%61ccess_token%3Dy",
              "https://example.org/file?foo=1&utm_medium=mail&X-Amz-Security-Token=key",
              "https://example.org/files?file[signature]=x&gclid=1", "https://x.com/test/status/edit?t=x",
              "https://x.com.evil.org/user/status/123?t=1", "https://example.org/?utm_custom_setting=yes",
              "https://example.org/?utm_source=x#access_token=secret", "https://checkout.stripe.com/c/test?utm_medium=m",
              "https://a.local/?utm_source=x", "https://127.0.0.1/?utm_source=x", "https://a.com:8000/?gclid=x",
              "https://user:pass@example.org/?gclid=x", "https://a.com/?next=https://b.org/?a=1&utm_source=x",
              "https://a.com/?foo=x&amp;utm_source=bar", "https://example.org/?q=bad%ZZ&utm_source=x",
              "https://example.org/?q=1&&utm_source=x", "prefix " + base + "?utm_source=x",
              base + "?utm_source=x\nhttps://example.org", "file:///tmp/a?utm_source=x",
              base + "?" + String(repeating: "key=a&", count: 128) + "gclid=1",
              base + "?gclid=" + String(repeating: "A", count: 32_768)] {
        expect(s, nil)
    }
}
