/* The teams in the gauntlet: name, team, decade, their real record that season, the five who started or finished games (PG to C), and the sixth man.
   The names have to match data/players.js. The gauntlet puts them in order of their record. */
window.RTT_LEGENDS = [
  ["'62 Warriors", 'GSW', 1960, '49-31', "Al Attles|Guy Rodgers|Paul Arizin|Tom Meschery|Wilt Chamberlain|Tom Gola"],
  ["'65 Celtics", 'BOS', 1960, '62-18', "K.C. Jones|Sam Jones|John Havlicek|Tom Heinsohn|Bill Russell|Tom Sanders"],
  ["'67 76ers", 'PHI', 1960, '68-13', "Wali Jones|Hal Greer|Chet Walker|Luke Jackson|Wilt Chamberlain|Billy Cunningham"],
  ["'72 Lakers", 'LAL', 1970, '69-13', "Jerry West|Gail Goodrich|Jim McMillian|Happy Hairston|Wilt Chamberlain|"],
  ["'73 Knicks", 'NYK', 1970, '57-25', "Walt Frazier|Earl Monroe|Bill Bradley|Dave DeBusschere|Willis Reed|Dick Barnett"],
  ["'74 Bucks", 'MIL', 1970, '59-23', "Lucius Allen|Oscar Robertson|Bob Dandridge|Curtis Perry|Kareem Abdul-Jabbar|Jon McGlocklin"],
  ["'77 Trail Blazers", 'POR', 1970, '49-33', "Lionel Hollins|Larry Steele|Bob Gross|Maurice Lucas|Bill Walton|Lloyd Neal"],
  ["'83 76ers", 'PHI', 1980, '65-17', "Maurice Cheeks|Andrew Toney|Julius Erving|Bobby Jones|Moses Malone|Clint Richardson"],
  ["'86 Celtics", 'BOS', 1980, '67-15', "Dennis Johnson|Danny Ainge|Larry Bird|Kevin McHale|Robert Parish|Scott Wedman"],
  ["'87 Lakers", 'LAL', 1980, '65-17', "Magic Johnson|Byron Scott|James Worthy|A.C. Green|Kareem Abdul-Jabbar|Michael Cooper"],
  ["'89 Pistons", 'DET', 1980, '63-19', "Isiah Thomas|Joe Dumars|Dennis Rodman|Rick Mahorn|Bill Laimbeer|Vinnie Johnson"],
  ["'93 Suns", 'PHX', 1990, '62-20', "Kevin Johnson|Dan Majerle|Cedric Ceballos|Charles Barkley|Mark West|Tom Chambers"],
  ["'94 Rockets", 'HOU', 1990, '58-24', "Kenny Smith|Vernon Maxwell|Robert Horry|Otis Thorpe|Hakeem Olajuwon|Sam Cassell"],
  ["'95 Magic", 'ORL', 1990, '57-25', "Anfernee Hardaway|Nick Anderson|Dennis Scott|Horace Grant|Shaquille O'Neal|Brian Shaw"],
  ["'96 SuperSonics", 'SEA', 1990, '64-18', "Gary Payton|Hersey Hawkins|Detlef Schrempf|Shawn Kemp|Sam Perkins|Nate McMillan"],
  ["'96 Bulls", 'CHI', 1990, '72-10', "Ron Harper|Michael Jordan|Scottie Pippen|Dennis Rodman|Luc Longley|Toni Kukoč"],
  ["'98 Jazz", 'UTA', 1990, '62-20', "John Stockton|Jeff Hornacek|Bryon Russell|Karl Malone|Greg Ostertag|Howard Eisley"],
  ["'01 Lakers", 'LAL', 2000, '56-26', "Derek Fisher|Kobe Bryant|Rick Fox|Robert Horry|Shaquille O'Neal|Devean George"],
  ["'02 Kings", 'SAC', 2000, '61-21', "Mike Bibby|Doug Christie|Peja Stojaković|Chris Webber|Vlade Divac|Bobby Jackson"],
  ["'04 Pistons", 'DET', 2000, '54-28', "Chauncey Billups|Richard Hamilton|Tayshaun Prince|Rasheed Wallace|Ben Wallace|Corliss Williamson"],
  ["'05 Spurs", 'SAS', 2000, '59-23', "Tony Parker|Manu Ginóbili|Bruce Bowen|Tim Duncan|Rasho Nesterović|Robert Horry"],
  ["'07 Suns", 'PHX', 2000, '61-21', "Steve Nash|Raja Bell|Shawn Marion|Boris Diaw|Amar'e Stoudemire|Leandro Barbosa"],
  ["'08 Celtics", 'BOS', 2000, '66-16', "Rajon Rondo|Ray Allen|Paul Pierce|Kevin Garnett|Kendrick Perkins|Tony Allen"],
  ["'11 Mavericks", 'DAL', 2010, '57-25', "Jason Kidd|Jason Terry|Shawn Marion|Dirk Nowitzki|Tyson Chandler|J.J. Barea"],
  ["'13 Heat", 'MIA', 2010, '66-16', "Mario Chalmers|Dwyane Wade|LeBron James|Udonis Haslem|Chris Bosh|Norris Cole"],
  ["'14 Spurs", 'SAS', 2010, '62-20', "Tony Parker|Danny Green|Kawhi Leonard|Tim Duncan|Tiago Splitter|Manu Ginóbili"],
  ["'16 Cavaliers", 'CLE', 2010, '57-25', "Kyrie Irving|J.R. Smith|LeBron James|Kevin Love|Tristan Thompson|Iman Shumpert"],
  ["'17 Warriors", 'GSW', 2010, '67-15', "Stephen Curry|Klay Thompson|Andre Iguodala|Kevin Durant|Draymond Green|Shaun Livingston"],
  ["'19 Raptors", 'TOR', 2010, '58-24', "Kyle Lowry|Fred VanVleet|Kawhi Leonard|Pascal Siakam|Serge Ibaka|Norman Powell"],
  ["'21 Bucks", 'MIL', 2020, '46-26', "Jrue Holiday|Pat Connaughton|Khris Middleton|Giannis Antetokounmpo|Brook Lopez|Bobby Portis"],
  ["'23 Nuggets", 'DEN', 2020, '53-29', "Jamal Murray|Kentavious Caldwell-Pope|Michael Porter Jr.|Aaron Gordon|Nikola Jokić|Bruce Brown"],
  ["'24 Celtics", 'BOS', 2020, '64-18', "Jrue Holiday|Derrick White|Jaylen Brown|Jayson Tatum|Kristaps Porziņģis|Al Horford"],
  ["'25 Thunder", 'OKC', 2020, '68-14', "Shai Gilgeous-Alexander|Luguentz Dort|Jalen Williams|Chet Holmgren|Isaiah Hartenstein|Cason Wallace"],
  ["'16 Warriors", 'GSW', 2010, '73-9', "Stephen Curry|Klay Thompson|Harrison Barnes|Draymond Green|Andrew Bogut|Andre Iguodala"]
];
/* The ones everybody knows. They come up about twice as often as the others */
window.RTT_BIG = ["'67 76ers", "'72 Lakers", "'86 Celtics", "'87 Lakers", "'89 Pistons", "'01 Lakers", "'08 Celtics", "'13 Heat", "'14 Spurs", "'16 Cavaliers", "'16 Warriors", "'17 Warriors"];
/* The secret game after all ten: the 1992 United States Olympic team. Name, record, coach, and the players with the team and decade their card comes from */
window.RTT_DREAM = ["'92 Dream Team", '8-0', 'Chuck Daly', "Magic Johnson LAL 1990|Michael Jordan CHI 1990|Larry Bird BOS 1990|Charles Barkley PHX 1990|David Robinson SAS 1990|Karl Malone UTA 1990"];
