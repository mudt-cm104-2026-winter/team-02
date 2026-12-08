## Why does the app run in a container at all?

A container basically bundles the app with everything it needs: the right Python version, the libraries and the start command. Because of that, it runs same on every computer, so we avoid problems that relate to working on only my laptop. Nobody has to install Python or the libraries by hand. They just build the image and run it. The container also keeps the app separated from the host computer, which is safer.

## Which base image, and why that one?

We use `python:3.12-slim`. It's an official Python image recommended by the professor, so it's trusted and kept up to date. The `3.12` fixes the Python version, so a future update can't break our app by surprise. The `slim` version contains only what's needed to run Python, which makes it much smaller than the full image and leaves fewer things that could have security holes or any other additional problems. 

## What does each step in your Dockerfile achieve?

- **`WORKDIR /srv`** sets the folder inside our container where the app lives, and all later commands that execute work in that specific folder.
- **`COPY requirements.txt .` + `RUN pip install ...`** install the libraries first. Docker remembers (caches) the finished steps, so if our code changes, it skips this slow step when rebuilding. `--no-cache-dir` also keeps the image smaller.
- **`COPY app/ app/`** copies our code in. It comes last because the code changes most often.
- **`EXPOSE 8000`** notes that the app uses port 8000. It's only info, the port is actually opened when the container is ran.
- **`useradd` + `USER app`** create a normal user and run the app as that user instead of root (admin). In case if someone hacks the app, they get very limited rights.
- **`CMD [...]`** starts the app with uvicorn. `0.0.0.0` lets connections from outside the container reach the app and with `127.0.0.1`, only the container itself could connect to it.