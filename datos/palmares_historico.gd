extends RefCounted
## Títulos históricos reales (aproximados, hasta la temporada 2025-26) de los
## clubes ingleses del juego, con el año en que terminó cada temporada
## ganada (2020 = temporada 2019-20). Los nombres son las parodias del juego.
##   premier      = First Division + Premier League
##   championship = Second Division / First Division (1992-2004) / Championship
##   league_one   = Third Division (Norte y Sur) / Second Division (1992-2004) / League One
## Los clubes que no aparecen empiezan sin títulos.

const COMPETICIONES := ["premier", "championship", "league_one", "fa_cup", "copa_liga", "champions"]

const TITULOS := {
	"Arsenol": {"premier": [1931, 1933, 1934, 1935, 1938, 1948, 1953, 1971, 1989, 1991, 1998, 2002, 2004, 2026], "fa_cup": [1930, 1936, 1950, 1971, 1979, 1993, 1998, 2002, 2003, 2005, 2014, 2015, 2017, 2020], "copa_liga": [1987, 1993]},
	"Aston Vella": {"premier": [1894, 1896, 1897, 1899, 1900, 1910, 1981], "championship": [1938, 1960], "league_one": [1972], "fa_cup": [1887, 1895, 1897, 1905, 1913, 1920, 1957], "copa_liga": [1961, 1975, 1977, 1994, 1996], "champions": [1982]},
	"Bornemouth": {"championship": [2015], "league_one": [1987]},
	"Brentfort": {"championship": [1935], "league_one": [1933, 1992]},
	"Brigthon": {"league_one": [1958, 2002, 2011]},
	"Chelsy": {"premier": [1955, 2005, 2006, 2010, 2015, 2017], "championship": [1984, 1989], "fa_cup": [1970, 1997, 2000, 2007, 2009, 2010, 2012, 2018], "copa_liga": [1965, 1998, 2005, 2007, 2015], "champions": [2012, 2021]},
	"Covintry City": {"championship": [1967, 2026], "league_one": [1936, 1964, 2020], "fa_cup": [1987]},
	"Cristal Palace": {"championship": [1979, 1994], "league_one": [1921], "fa_cup": [2025]},
	"Everten": {"premier": [1891, 1915, 1928, 1932, 1939, 1963, 1970, 1985, 1987], "championship": [1931], "fa_cup": [1906, 1933, 1966, 1984, 1995]},
	"Fulhem": {"championship": [1949, 2001, 2022], "league_one": [1932, 1999]},
	"Hul City": {"league_one": [1933, 1949, 1966]},
	"Ipswitch Town": {"premier": [1962], "championship": [1961, 1968, 1992], "league_one": [1954, 1957], "fa_cup": [1978]},
	"Leds United": {"premier": [1969, 1974, 1992], "championship": [1924, 1964, 1990, 2020, 2025], "fa_cup": [1972], "copa_liga": [1968]},
	"Liverpul": {"premier": [1901, 1906, 1922, 1923, 1947, 1964, 1966, 1973, 1976, 1977, 1979, 1980, 1982, 1983, 1984, 1986, 1988, 1990, 2020, 2025], "championship": [1894, 1896, 1905, 1962], "fa_cup": [1965, 1974, 1986, 1989, 1992, 2001, 2006, 2022], "copa_liga": [1981, 1982, 1983, 1984, 1995, 2001, 2003, 2012, 2022, 2024], "champions": [1977, 1978, 1981, 1984, 2005, 2019]},
	"Menchester City": {"premier": [1937, 1968, 2012, 2014, 2018, 2019, 2021, 2022, 2023, 2024], "championship": [1899, 1903, 1910, 1928, 1947, 1966, 2002], "fa_cup": [1904, 1934, 1956, 1969, 2011, 2019, 2023, 2026], "copa_liga": [1970, 1976, 2014, 2016, 2018, 2019, 2020, 2021, 2026], "champions": [2023]},
	"Menchester United": {"premier": [1908, 1911, 1952, 1956, 1957, 1965, 1967, 1993, 1994, 1996, 1997, 1999, 2000, 2001, 2003, 2007, 2008, 2009, 2011, 2013], "championship": [1936, 1975], "fa_cup": [1909, 1948, 1963, 1977, 1983, 1985, 1990, 1994, 1996, 1999, 2004, 2016, 2024], "copa_liga": [1992, 2006, 2009, 2010, 2017, 2023], "champions": [1968, 1999, 2008]},
	"Newcastel": {"premier": [1905, 1907, 1909, 1927], "championship": [1965, 1993, 2010], "fa_cup": [1910, 1924, 1932, 1951, 1952, 1955], "copa_liga": [2025]},
	"Notingham Forest": {"premier": [1978], "championship": [1907, 1922, 1998], "league_one": [1951], "fa_cup": [1898, 1959], "copa_liga": [1978, 1979, 1989, 1990], "champions": [1979, 1980]},
	"Sunderlund": {"premier": [1892, 1893, 1895, 1902, 1913, 1936], "championship": [1976, 1996, 1999, 2005, 2007], "league_one": [1988], "fa_cup": [1937, 1973]},
	"Tottenhem": {"premier": [1951, 1961], "championship": [1920, 1950], "fa_cup": [1901, 1921, 1961, 1962, 1967, 1981, 1982, 1991], "copa_liga": [1971, 1973, 1999, 2008]},
	"Birmingam City": {"championship": [1893, 1921, 1948, 1955], "league_one": [1995, 2025], "copa_liga": [1963, 2011]},
	"Blackburm Rovers": {"premier": [1912, 1914, 1995], "championship": [1939], "league_one": [1975], "fa_cup": [1884, 1885, 1886, 1890, 1891, 1928], "copa_liga": [2002]},
	"Bolton Wanderes": {"championship": [1909, 1978, 1997], "league_one": [1973], "fa_cup": [1923, 1926, 1929, 1958]},
	"Bristel City": {"championship": [1906], "league_one": [1923, 1927, 1955, 2015]},
	"Burnly": {"premier": [1921, 1960], "championship": [1898, 1973, 2016, 2023], "league_one": [1982], "fa_cup": [1914]},
	"Cardif City": {"championship": [2013], "fa_cup": [1927]},
	"Charlton Atletic": {"championship": [2000], "league_one": [1929, 1935, 2012], "fa_cup": [1947]},
	"Derbi County": {"premier": [1972, 1975], "championship": [1912, 1915, 1969, 1987], "league_one": [1957], "fa_cup": [1946]},
	"Lincon City": {"league_one": [1932, 1948, 1952]},
	"Middlesbro": {"championship": [1927, 1929, 1974, 1995], "copa_liga": [2004]},
	"Milwall": {"championship": [1988], "league_one": [1928, 1938, 2001]},
	"Norwich Citi": {"championship": [1972, 1986, 2004, 2019, 2021], "league_one": [1934, 2010], "copa_liga": [1962, 1985]},
	"Portsmouht": {"premier": [1949, 1950], "championship": [2003], "league_one": [1924, 1962, 1983, 2024], "fa_cup": [1939, 2008]},
	"Prestom North End": {"premier": [1889, 1890], "championship": [1904, 1913, 1951], "league_one": [1971, 2000], "fa_cup": [1889, 1938]},
	"Queens Park Rangerz": {"championship": [1983, 2011], "league_one": [1948, 1967], "copa_liga": [1967]},
	"Sheffield Unitd": {"premier": [1898], "championship": [1953], "league_one": [2017], "fa_cup": [1899, 1902, 1915, 1925]},
	"Southamton": {"league_one": [1922, 1960], "fa_cup": [1976]},
	"Stoke Citi": {"championship": [1933, 1963], "league_one": [1927, 1993], "copa_liga": [1972]},
	"Swansea Citi": {"league_one": [1925, 1949, 2008], "copa_liga": [2013]},
	"Watfort": {"league_one": [1969, 1998]},
	"West Bromich Albion": {"premier": [1920], "championship": [1902, 1911, 2008], "fa_cup": [1888, 1892, 1931, 1954, 1968], "copa_liga": [1966]},
	"West Hamm": {"championship": [1958, 1981], "fa_cup": [1964, 1975, 1980]},
	"Wolverhamton": {"premier": [1954, 1958, 1959], "championship": [1932, 1977, 2009, 2018], "league_one": [1924, 1989, 2014], "fa_cup": [1893, 1908, 1949, 1960], "copa_liga": [1974, 1980]},
	"Wrexam": {"league_one": [1978]},
	"Barnsli": {"league_one": [1934, 1939, 1955], "fa_cup": [1912]},
	"Blackpol": {"championship": [1930], "fa_cup": [1953]},
	"Bradfort City": {"championship": [1908], "league_one": [1929, 1985], "fa_cup": [1911]},
	"Cambrige United": {"league_one": [1991]},
	"Doncastr Rovers": {"league_one": [1935, 1947, 1950, 2013]},
	"Huddersfeld": {"premier": [1924, 1925, 1926], "championship": [1970], "fa_cup": [1922]},
	"Leicester Citi": {"premier": [2016], "championship": [1925, 1937, 1954, 1957, 1971, 1980, 2014, 2024], "league_one": [2009], "copa_liga": [1964, 1997, 2000]},
	"Leiton Orient": {"league_one": [1956, 1970]},
	"Lutom Town": {"championship": [1982], "league_one": [1937, 2005], "copa_liga": [1988]},
	"Mansfeld Town": {"league_one": [1977]},
	"Nots County": {"championship": [1897, 1914, 1923], "league_one": [1931, 1950], "fa_cup": [1894]},
	"Oxfort United": {"championship": [1985], "league_one": [1968, 1984], "copa_liga": [1986]},
	"Plimouth Argyle": {"league_one": [1930, 1952, 1959, 2004, 2023]},
	"Redding": {"championship": [2006, 2012], "league_one": [1926, 1986, 1994]},
	"Sheffield Wensday": {"premier": [1903, 1904, 1929, 1930], "championship": [1900, 1926, 1952, 1956, 1959], "fa_cup": [1896, 1907, 1935], "copa_liga": [1991]},
	"Stockpor County": {"league_one": [1922, 1937]},
	"Wigan Atletic": {"league_one": [2003, 2016, 2018], "fa_cup": [2013]},
}


## {comp: cantidad} de los títulos históricos de un club.
static func de(club: String) -> Dictionary:
	var r := {}
	for comp in COMPETICIONES:
		r[comp] = anios(club, comp).size()
	return r


## Años (fin de temporada) en que el club ganó esa competición.
static func anios(club: String, comp: String) -> Array:
	return TITULOS.get(club, {}).get(comp, [])


## 2020 -> "2019-20"
static func temporada(anio_fin: int) -> String:
	return "%d-%02d" % [anio_fin - 1, anio_fin % 100]
