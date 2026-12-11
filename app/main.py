"""Study Resources application using the PostgreSQL storage module."""

from pathlib import Path

from fastapi import FastAPI, Form, HTTPException, Request
from fastapi.responses import RedirectResponse
from fastapi.staticfiles import StaticFiles
from fastapi.templating import Jinja2Templates

from app import storage


BASE_DIR = Path(__file__).resolve().parent
app = FastAPI()
app.mount("/static", StaticFiles(directory=str(BASE_DIR / "static")), name="static")
templates = Jinja2Templates(directory=str(BASE_DIR / "templates"))


def load():
    """Return resources and categories from PostgreSQL, not resources.json."""
    entries = storage.all_entries()
    return {
        "categories": [
            entry["name"]
            for entry in entries
            if entry.get("_type") == "category" and entry.get("name")
        ],
        "resources": [
            entry for entry in entries if entry.get("_type") != "category"
        ],
    }


def save_resource(topic, material, url, category):
    """Create a resource through the instructor-provided storage API."""
    return storage.add_entry(
        _type="resource",
        topic=topic,
        material=material,
        url=url,
        category=category,
    )


def save_category(name):
    """Store categories in the same persistent PostgreSQL entries table."""
    return storage.add_entry(_type="category", name=name)


def print_resource(i, resource):
    print(f"{i}. {resource['topic']}")
    print(f"   Category: {resource.get('category', 'Uncategorized')}")
    print(f"   Material: {resource['material']}")
    print(f"   URL: {resource['url']}")


def pick_category(data):
    categories = data["categories"]
    if not categories:
        print("No categories yet. Saving as Uncategorized.")
        return "Uncategorized"
    for i, category in enumerate(categories, 1):
        print(f"{i}. {category}")
    choice = input("Category number (Enter to skip): ")
    if choice.isdigit() and 1 <= int(choice) <= len(categories):
        return categories[int(choice) - 1]
    return "Uncategorized"


def add_resource(data):
    topic = input("Topic: ")
    material = input("Material: ")
    url = input("URL: ")
    category = pick_category(data)
    save_resource(topic, material, url, category)
    print("Saved.\n")


def show_resources(data):
    if not data["resources"]:
        print("No resources yet.\n")
        return
    for i, resource in enumerate(data["resources"], 1):
        print_resource(i, resource)
    print()


def add_category(data):
    name = input("Category name: ").strip()
    if not name:
        print("Name can't be empty.\n")
    elif name in data["categories"]:
        print("Category already exists.\n")
    else:
        save_category(name)
        print("Category added.\n")


def browse_categories(data):
    categories = data["categories"]
    if not categories:
        print("No categories yet.\n")
        return
    for i, category in enumerate(categories, 1):
        print(f"{i}. {category}")
    choice = input("Category number: ")
    if not (choice.isdigit() and 1 <= int(choice) <= len(categories)):
        print("Invalid choice.\n")
        return
    category = categories[int(choice) - 1]
    found = [r for r in data["resources"] if r.get("category") == category]
    if not found:
        print(f"No resources in {category}.\n")
        return
    print(f"\n--- {category} ---")
    for i, resource in enumerate(found, 1):
        print_resource(i, resource)
    print()


@app.get("/")
def home(request: Request, category: str = ""):
    data = load()
    entries = data["resources"]
    if category:
        entries = [
            resource for resource in entries
            if resource.get("category", "Uncategorized") == category
        ]
    return templates.TemplateResponse(
        request,
        "index.html",
        {
            "entries": entries,
            "categories": data["categories"],
            "selected_category": category,
        },
    )


@app.post("/add")
def add_web_resource(
    topic: str = Form(""),
    material: str = Form(""),
    url: str = Form(""),
    category: str = Form("Uncategorized"),
    thing: str = Form(""),
    person: str = Form(""),
):
    # The instructor's check-stage-2.sh submits "thing" and "person".
    # Accept both those names and our application's "topic" and "material".
    topic = (topic or thing).strip()
    material = (material or person).strip()
    if not topic or not material:
        raise HTTPException(status_code=422, detail="Topic and material are required")

    data = load()
    if category not in data["categories"]:
        category = "Uncategorized"

    save_resource(topic, material, url, category)
    return RedirectResponse(url="/", status_code=303)


@app.post("/categories")
def add_web_category(name: str = Form(...)):
    name = name.strip()
    if name and name not in load()["categories"]:
        save_category(name)
    return RedirectResponse(url="/", status_code=303)


if __name__ == "__main__":
    while True:
        data = load()
        print("1) Add resource  2) Show resources  3) Add category  "
              "4) Browse categories  5) Quit")
        choice = input("> ")
        if choice == "1":
            add_resource(data)
        elif choice == "2":
            show_resources(data)
        elif choice == "3":
            add_category(data)
        elif choice == "4":
            browse_categories(data)
        elif choice == "5":
            break
        else:
            print("Invalid choice.\n")
