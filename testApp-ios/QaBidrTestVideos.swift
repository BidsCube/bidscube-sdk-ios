import Foundation

/// Publisher-provided CTV MP4 samples for interstitial (skip after 15s) vs rewarded (no Skip).
/// Order matches publisher list: 2mdn itag309 → Kerv → 2mdn itag18 → TCL.
enum QaBidrTestVideos {
    struct Sample: Identifiable, Hashable {
        let id: String
        let label: String
        let url: String
    }

    static let samples: [Sample] = [
        Sample(
            id: "2mdn-309",
            label: "2mdn itag309 web_ads",
            url: "https://rr4---sn-4g5lznlz.c.2mdn.net/videoplayback/id/d6cb8bc98177daed/itag/309/source/web_video_ads/xpc/EgVovf3BOg%3D%3D/ctier/L/acao/yes/ip/0.0.0.0/ipbits/0/expire/3932899864/sparams/acao,ctier,expire,id,ip,ipbits,itag,met,mh,mip,mm,mn,ms,mv,mvi,pl,rms,source,xpc/signature/26DF69D56495E497400C9EC00F81CAE0DDA44725.0CDD1BDDD2712A24C974D5CCD9B5C5BBF5697445/key/cms1/met/1791965354,/mh/ye/pl/21/rms/onc,onc/redirect_counter/1/rm/sn-3c2es7d/rrc/40/req_id/276d39b73a8ea3ee/cms_redirect/yes/mip/109.104.167.149/mm/34/mn/sn-4g5lznlz/ms/ltu/mt/1791964897/mv/m/mvi/4?file=file.mp4"
        ),
        Sample(
            id: "kerv-1080",
            label: "Kerv 1080",
            url: "https://rcdn.kervinteractive.com/video/prod/01M2RK4NH11PHYQGDTPYEJH43H-1080.mp4"
        ),
        Sample(
            id: "2mdn-18",
            label: "2mdn itag18 web_ads",
            url: "https://rr9---sn-3c27snel.c.2mdn.net/videoplayback/id/19fdeec8cdbe833e/itag/18/source/web_video_ads/xpc/EgVovf3BOg%3D%3D/ctier/L/acao/yes/ip/0.0.0.0/ipbits/0/expire/3921856405/sparams/acao,ctier,expire,id,ip,ipbits,itag,met,mh,mip,mm,mn,ms,mv,mvi,pl,rms,source,xpc/signature/34A0F5C29AE9742402F6C1B94C42135BA837C228.5626306092164D0DBAF98CAE373B927D2C803ADC/key/cms1/cms_redirect/yes/met/1790073104,/mh/oN/mip/109.104.167.149/mm/42/mn/sn-3c27snel/ms/onc/mt/1790072474/mv/u/mvi/9/pl/25/rms/onc,onc/file/file.mp4"
        ),
        Sample(
            id: "tcl-qm8l",
            label: "TCL QM8L MEDLO",
            url: "https://media.bidr.io/dsp/121/9305/503470_TCL_QM8L_MP4_MEDLO.mp4"
        )
    ]

    static func interstitialVast(_ sample: Sample) -> String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <VAST version="3.0">
          <Ad id="qa-inter-\(sample.id)">
            <InLine>
              <AdSystem>BidscubeQA</AdSystem>
              <AdTitle><![CDATA[\(sample.label) interstitial 15s skip]]></AdTitle>
              <Impression><![CDATA[https://example.com/t?e=impression&fmt=inter]]></Impression>
              <Creatives>
                <Creative>
                  <Linear skipoffset="00:00:15">
                    <Duration>00:00:30</Duration>
                    <TrackingEvents>
                      <Tracking event="start"><![CDATA[https://example.com/t?e=start&fmt=inter]]></Tracking>
                      <Tracking event="complete"><![CDATA[https://example.com/t?e=complete&fmt=inter]]></Tracking>
                      <Tracking event="skip"><![CDATA[https://example.com/t?e=skip&fmt=inter]]></Tracking>
                    </TrackingEvents>
                    <MediaFiles>
                      <MediaFile delivery="progressive" type="video/mp4" width="1280" height="720">
                        <![CDATA[\(sample.url)]]>
                      </MediaFile>
                    </MediaFiles>
                  </Linear>
                </Creative>
              </Creatives>
            </InLine>
          </Ad>
        </VAST>
        """
    }

    static func rewardedVast(_ sample: Sample) -> String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <VAST version="3.0">
          <Ad id="qa-reward-\(sample.id)">
            <InLine>
              <AdSystem>BidscubeQA</AdSystem>
              <AdTitle><![CDATA[\(sample.label) rewarded no-skip]]></AdTitle>
              <Impression><![CDATA[https://example.com/t?e=impression&fmt=reward]]></Impression>
              <Creatives>
                <Creative>
                  <Linear>
                    <Duration>00:00:30</Duration>
                    <TrackingEvents>
                      <Tracking event="start"><![CDATA[https://example.com/t?e=start&fmt=reward]]></Tracking>
                      <Tracking event="complete"><![CDATA[https://example.com/t?e=complete&fmt=reward]]></Tracking>
                    </TrackingEvents>
                    <MediaFiles>
                      <MediaFile delivery="progressive" type="video/mp4" width="1280" height="720">
                        <![CDATA[\(sample.url)]]>
                      </MediaFile>
                    </MediaFiles>
                  </Linear>
                </Creative>
              </Creatives>
            </InLine>
          </Ad>
        </VAST>
        """
    }
}
