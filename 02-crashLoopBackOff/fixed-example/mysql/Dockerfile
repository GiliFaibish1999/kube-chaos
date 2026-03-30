FROM mysql:8.4.8

# Define DB
COPY ./spells_db.sql /docker-entrypoint-initdb.d/init.sql

COPY ./spells_db.sql /

RUN chown -R mysql:mysql /docker-entrypoint-initdb.d/

RUN mkdir -p /docker-entrypoint-initdb.d && mv /spells_db.sql /docker-entrypoint-initdb.d/spells_db.sql

RUN chmod 777 /etc/my.cnf

RUN sed -i '/^\[mysqld\]/a mysql_native_password=ON' /etc/my.cnf

RUN chmod 644 /etc/my.cnf

EXPOSE 3306 33060
CMD ["mysqld", "--character-set-server=utf8mb4", "--collation-server=utf8mb4_unicode_ci"]
