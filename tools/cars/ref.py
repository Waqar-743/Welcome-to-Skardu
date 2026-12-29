"""Download photo references for the review sheets only. Run on Colab."""
from urllib.request import Request, urlopen
from zipfile import ZipFile

SOURCES = {
    "5-1": "https://cdn.dealeraccelerate.com/rkm/1/5146/380585/1920x1440/1978-jeep-cj-5",
    "0-6": "https://cdn.dealeraccelerate.com/rkm/1/5146/380426/1920x1440/1978-jeep-cj-5",
    "0-8": "https://static.wixstatic.com/media/97919f_f89b2586bbcb496c9360580de5acee76~mv2.jpg/v1/fill/w_866%2Ch_649%2Cq_90%2Cenc_avif%2Cquality_auto/97919f_f89b2586bbcb496c9360580de5acee76~mv2.jpg",
    "1-8": "https://images.classic.com/vehicles/39265df9382a52e93defb96918e4fbc3ad0d1a80.jpg?fit=crop&h=676&w=1200",
    "6-11": "https://www.kingschariot.com/imagetag/662/8/f/Used-1995-Toyota-Land-Cruiser-80-SERIES-BEAUTIFUL%21-1706287264.jpg",
    "1-2": "https://images.squarespace-cdn.com/content/v1/59da3b5780bd5eadd87909ae/1605977294467-OFLHAQLRBF9TD6U1T48O/5%2B%281%29.jpg?format=2500w",
    "2-4": "https://2.bp.blogspot.com/-JYNdQW4sR58/Th7_sKzlkMI/AAAAAAABKGg/-pG4vKBh-pI/s1600/2012_Toyota-Hilux_001.jpg",
    "2-0": "https://cdn.ennxo.com/uploads/products/640/38c0ee87e2974636af8432b44d8b091a.jpg",
    "2-9": "https://1.bp.blogspot.com/-8_zdt_j588w/T6G0vmBZxrI/AAAAAAAASHQ/fA0GNHD_i2s/s1600/Hilux-2012-2.7-flex.jpg",
    "3-3": "https://s3.us-east-2.amazonaws.com/prod.mm.com/img/readerrides/IMG_0445.jpeg",
    "6-8": "https://images.milanuncios.com/api/v1/ma-ad-media-pro/images/4c4526ba-b770-4145-886a-ed4a9001c6ad?rule=detail_640x480",
    "4-1": "https://angliacarauctions.co.uk/images/lots/2555/334~1/0003_qdPPlz_lg.jpeg"
}

if __name__ == "__main__":
    with ZipFile("/content/photos.zip", "w") as archive:
        for key,url in SOURCES.items():
            name=f"ref{key}.jpg"
            try:
                with urlopen(Request(url,headers={"User-Agent":"Mozilla/5.0"}),timeout=12) as response:
                    archive.writestr(name,response.read())
            except OSError as reason:
                print("Missing",name,reason)
