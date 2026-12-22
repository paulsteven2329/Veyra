"""Check compiled social routes in Chrome using an offline browser session."""
from playwright.sync_api import sync_playwright

ORIGIN = "http://localhost:7357"

def check():
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(channel="chrome", headless=True)
        page = browser.new_page(viewport={"width": 1320, "height": 880})
        page.set_default_timeout(16000)
        errors = []
        page.on("pageerror", lambda exc: errors.append(str(exc)))
        page.route("**/*", lambda route: route.continue_() if route.request.url.startswith(ORIGIN + "/") else route.abort())

        def enable():
            button = page.locator("flt-semantics-placeholder")
            button.wait_for(state="attached")
            button.evaluate("el => el.click()")

        for path, label in [
            ("/home", "Sign in with Google"), ("/explore", "Sign in with Google"),
            ("/create", "Sign in with Google"), ("/notifications", "Sign in with Google"),
            ("/bookmarks", "Sign in with Google"), ("/connections", "Sign in with Google"), ("/connect", "Connect Google account"),
            ("/profile", "Sign in with Google"), ("/settings", "Settings"),
        ]:
            page.goto(ORIGIN + path)
            enable()
            page.get_by_text(label, exact=True).first.wait_for()
            assert not errors, errors
            print(path, "passed", flush=True)
        page.set_viewport_size({"width": 390, "height": 844})
        page.goto(ORIGIN + "/home")
        enable()
        page.get_by_role("button", name="Menu").click()
        page.get_by_text("Explore", exact=True).first.click()
        page.wait_for_url(ORIGIN + "/explore")
        page.get_by_text("Sign in with Google", exact=True).first.wait_for()
        assert not errors, errors
        browser.close()

if __name__ == "__main__":
    check()
