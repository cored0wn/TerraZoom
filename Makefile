.PHONY: check zip clean
check:
	python3 -I tools/check.py
zip:
	python3 -I tools/make_zip.py dev dist
clean:
	rm -rf dist
