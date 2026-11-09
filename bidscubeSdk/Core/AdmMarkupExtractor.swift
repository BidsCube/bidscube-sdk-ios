import Foundation

enum AdmMarkupExtractor {
    enum WrapStyle {
        case banner
        case image
    }

    static func stripDocumentWrite(_ html: String) -> String {
        html
            .replacingOccurrences(of: "document.write(", with: "")
            .replacingOccurrences(of: ");", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func wrappedHTML(_ body: String, style: WrapStyle) -> String {
        let css: String
        switch style {
        case .banner:
            css = """
                body { 
                    margin: 0; 
                    padding: 0; 
                    overflow: hidden; 
                    background: transparent;
                }
                * { 
                    box-sizing: border-box; 
                }
                img {
                    max-width: 100%;
                    height: auto;
                    display: block;
                }
            """
        case .image:
            css = """
                body { margin: 0; padding: 0; overflow: hidden; }
                * { box-sizing: border-box; }
            """
        }

        return """
        <!DOCTYPE html>
        <html>
        <head>
            <meta charset="utf-8">
            <meta name="viewport" content="width=device-width, initial-scale=1.0">
            <style>
        \(css)
            </style>
        </head>
        <body>
            \(body)
        </body>
        </html>
        """
    }

    /// Banner: wrap only when `document.write` is present; otherwise return original markup.
    static func htmlForWebView(_ htmlContent: String, style: WrapStyle) -> String {
        switch style {
        case .banner:
            guard htmlContent.contains("document.write(") else { return htmlContent }
            return wrappedHTML(stripDocumentWrite(htmlContent), style: .banner)
        case .image:
            return wrappedHTML(stripDocumentWrite(htmlContent), style: .image)
        }
    }
}
