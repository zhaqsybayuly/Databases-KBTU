-- Lab Work 10: SQL Transactions and Isolation Levels
-- Student: Kamal Zhanserik
-- Student ID: 25B031305
-- PostgreSQL 17, DataGrip
--
-- Tasks 1-3, Exercise 1 and Exercise 2 run in one session (this file, top to bottom).
-- Tasks 4-6, Exercise 3 and Exercise 4 need TWO sessions at the same time, so they are
-- written below as "Terminal 1 / Terminal 2" steps in comments, with the results I got.
-- In DataGrip: open two consoles on postgres@localhost (Ctrl+Shift+F10 / "New Query Console"),
-- run SET search_path TO lab10; in both, and execute the steps in the order of the numbers.

DROP SCHEMA IF EXISTS lab10 CASCADE;
CREATE SCHEMA lab10;
SET search_path TO lab10;


-- ==================== 3.1 SETUP ====================

CREATE TABLE accounts (
    id      SERIAL PRIMARY KEY,
    name    VARCHAR(100) NOT NULL,
    balance DECIMAL(10, 2) DEFAULT 0.00
);

CREATE TABLE products (
    id      SERIAL PRIMARY KEY,
    shop    VARCHAR(100) NOT NULL,
    product VARCHAR(100) NOT NULL,
    price   DECIMAL(10, 2) NOT NULL
);

INSERT INTO accounts (name, balance) VALUES
    ('Alice', 1000.00),
    ('Bob', 500.00),
    ('Wally', 750.00);

INSERT INTO products (shop, product, price) VALUES
    ('Joe''s Shop', 'Coke', 2.50),
    ('Joe''s Shop', 'Pepsi', 3.00);

SELECT * FROM accounts ORDER BY id;
-- id | name  | balance
--  1 | Alice | 1000.00
--  2 | Bob   |  500.00
--  3 | Wally |  750.00


-- ==================== 3.2 TASK 1: COMMIT ====================

BEGIN;
UPDATE accounts SET balance = balance - 100.00
    WHERE name = 'Alice';
UPDATE accounts SET balance = balance + 100.00
    WHERE name = 'Bob';
COMMIT;

SELECT * FROM accounts ORDER BY id;
-- id | name  | balance
--  1 | Alice |  900.00
--  2 | Bob   |  600.00
--  3 | Wally |  750.00
/*
a) Alice 900.00, Bob 600.00.
b) A transfer is one operation: money leaves one account and comes to another.
   In one transaction both UPDATEs happen together or none of them happens (atomicity),
   so money can't disappear or appear from nowhere.
c) Without a transaction the first UPDATE would already be saved: Alice loses 100,
   Bob never gets it, 100 is just lost. With a transaction, after the crash the
   uncommitted change is undone and both balances stay as before.
*/


-- ==================== 3.3 TASK 2: ROLLBACK ====================

BEGIN;
UPDATE accounts SET balance = balance - 500.00
    WHERE name = 'Alice';
SELECT * FROM accounts WHERE name = 'Alice';
-- id | name  | balance
--  1 | Alice |  400.00
-- Oops! Wrong amount, let's undo
ROLLBACK;

SELECT * FROM accounts WHERE name = 'Alice';
-- id | name  | balance
--  1 | Alice |  900.00
/*
a) 400.00 (900 - 500), but only visible inside this transaction.
b) 900.00 again - ROLLBACK cancelled the UPDATE.
c) When something goes wrong in the middle: a wrong amount, not enough money,
   a constraint error, the payment service failed, the user pressed "cancel",
   or the program caught an exception - then everything done so far is undone.
*/


-- ==================== 3.4 TASK 3: SAVEPOINT ====================

BEGIN;
UPDATE accounts SET balance = balance - 100.00
    WHERE name = 'Alice';
SAVEPOINT my_savepoint;
UPDATE accounts SET balance = balance + 100.00
    WHERE name = 'Bob';
-- Oops, should transfer to Wally instead
ROLLBACK TO my_savepoint;
UPDATE accounts SET balance = balance + 100.00
    WHERE name = 'Wally';
COMMIT;

SELECT * FROM accounts ORDER BY id;
-- id | name  | balance
--  1 | Alice |  800.00
--  2 | Bob   |  600.00
--  3 | Wally |  850.00
/*
a) Alice 800.00, Bob 600.00, Wally 850.00.
b) Inside the transaction Bob got +100 for a moment, but ROLLBACK TO my_savepoint
   undid it. In the final (committed) state Bob was not credited - he still has 600.
c) Only the part after the savepoint is undone. Alice's -100 stays, so I don't have
   to start again and repeat the work that was correct. With a new transaction I would
   have to roll back everything and redo it.
*/


-- ==================== 3.5 TASK 4: READ COMMITTED vs SERIALIZABLE (two sessions) ====================
/*
Scenario A: READ COMMITTED
 1. T1: BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
 2. T1: SELECT * FROM products WHERE shop = 'Joe''s Shop';
        id | shop       | product | price
         1 | Joe's Shop | Coke    | 2.50
         2 | Joe's Shop | Pepsi   | 3.00
 3. T2: BEGIN;
 4. T2: DELETE FROM products WHERE shop = 'Joe''s Shop';
 5. T2: INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Fanta', 3.50);
 6. T2: COMMIT;
 7. T1: SELECT * FROM products WHERE shop = 'Joe''s Shop';
        id | shop       | product | price
         3 | Joe's Shop | Fanta   | 3.50
 8. T1: COMMIT;

Scenario B: SERIALIZABLE (data reset to Coke, Pepsi first)
 1. T1: BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;
 2. T1: SELECT * FROM products WHERE shop = 'Joe''s Shop';
        1 | Joe's Shop | Coke  | 2.50
        2 | Joe's Shop | Pepsi | 3.00
 3-6. T2: same BEGIN / DELETE / INSERT Fanta / COMMIT
 7. T1: SELECT * FROM products WHERE shop = 'Joe''s Shop';
        1 | Joe's Shop | Coke  | 2.50
        2 | Joe's Shop | Pepsi | 3.00      <- still the old data
 8. T1: COMMIT;
 9. T1: SELECT ... (new transaction)
        3 | Joe's Shop | Fanta | 3.50

a) Before T2 commits: Coke and Pepsi. After T2 commits: only Fanta.
   The same SELECT in the same transaction gave a different result.
b) Coke and Pepsi both times. T2's changes become visible only after T1 ends.
c) READ COMMITTED takes a new snapshot for every statement, so each SELECT sees
   everything committed up to that moment (non-repeatable reads and phantoms possible).
   SERIALIZABLE takes one snapshot at the first statement and uses it for the whole
   transaction, so T1 sees a stable picture, as if T1 ran completely before T2.
   (If T1 had also tried to change these rows, PostgreSQL would cancel one of the
   transactions with a serialization error instead of letting them mix.)
*/


-- ==================== 3.6 TASK 5: PHANTOM READ, REPEATABLE READ (two sessions) ====================
/*
State before: Joe's Shop has only Fanta 3.50 (after Task 4)
 1. T1: BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
 2. T1: SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop';
        max  | min
        3.50 | 3.50
 3. T2: BEGIN;
 4. T2: INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Sprite', 4.00);
 5. T2: COMMIT;
 6. T1: SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop';
        max  | min
        3.50 | 3.50      <- Sprite is not seen
 7. T1: COMMIT;
 8. T1: same SELECT again -> 4.00 | 3.50

 for comparison, the same with READ COMMITTED, step 6 gives 4.00 | 3.50 (phantom).

a) No. Inside the REPEATABLE READ transaction T1 does not see Sprite, MAX stays 3.50.
   It sees it only after its own COMMIT.
b) A phantom read is when a transaction runs the same query with the same condition
   twice and the second time there are NEW rows (or rows are missing), because another
   transaction inserted/deleted rows that match the condition and committed.
c) By the SQL standard: SERIALIZABLE. In PostgreSQL REPEATABLE READ also prevents
   phantoms (it uses one snapshot for the whole transaction), which is what we saw here.
*/


-- ==================== 3.7 TASK 6: DIRTY READ, READ UNCOMMITTED (two sessions) ====================
/*
State before: Fanta 3.50, Sprite 4.00
 1. T1: BEGIN TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
 2. T1: SELECT * FROM products WHERE shop = 'Joe''s Shop';
        Fanta 3.50, Sprite 4.00
 3. T2: BEGIN;
 4. T2: UPDATE products SET price = 99.99 WHERE product = 'Fanta';   (not committed)
 5. T1: SELECT * FROM products WHERE shop = 'Joe''s Shop';
        Fanta 3.50, Sprite 4.00      <- 99.99 is NOT seen
 6. T2: ROLLBACK;
 7. T1: SELECT * FROM products WHERE shop = 'Joe''s Shop';
        Fanta 3.50, Sprite 4.00
 8. T1: COMMIT;

a) No, in PostgreSQL T1 did not see 99.99. PostgreSQL accepts READ UNCOMMITTED but
   treats it exactly as READ COMMITTED, dirty reads are never possible in PostgreSQL.
   In a DBMS that really allows it (for example SQL Server), T1 would see 99.99 -
   a price that was never committed and was rolled back. That is the problem: T1 could
   use a value that never officially existed (show it to a customer, charge it, etc).
b) A dirty read is reading data written by another transaction that has not committed
   yet. If that transaction rolls back, the data you read never existed.
c) Because decisions are made on data that may disappear. Results can be wrong and
   inconsistent. It's only acceptable for rough statistics where accuracy doesn't matter.
*/


-- ==================== 4. INDEPENDENT EXERCISES ====================

-- Exercise 1: transfer $200 from Bob to Wally only if Bob has enough money
-- the DO block checks the balance and raises an exception if it's too low;
-- an exception aborts the whole transaction, so nothing is changed in that case
BEGIN;
DO $$
DECLARE
    v_balance DECIMAL(10, 2);
BEGIN
    -- FOR UPDATE locks Bob's row so nobody changes it between the check and the update
    SELECT balance INTO v_balance FROM accounts WHERE name = 'Bob' FOR UPDATE;

    IF v_balance IS NULL THEN
        RAISE EXCEPTION 'Account Bob not found';
    END IF;
    IF v_balance < 200.00 THEN
        RAISE EXCEPTION 'Insufficient funds: Bob has %, needs 200.00', v_balance;
    END IF;

    UPDATE accounts SET balance = balance - 200.00 WHERE name = 'Bob';
    UPDATE accounts SET balance = balance + 200.00 WHERE name = 'Wally';
    RAISE NOTICE 'Transfer done: 200.00 from Bob to Wally';
END $$;
COMMIT;
-- NOTICE:  Transfer done: 200.00 from Bob to Wally

SELECT * FROM accounts ORDER BY id;
-- id | name  | balance
--  1 | Alice |  800.00
--  2 | Bob   |  400.00
--  3 | Wally | 1050.00

/* test with not enough money (Bob has 400, tries to send 1000):
BEGIN;
DO $$
DECLARE
    v_balance DECIMAL(10, 2);
BEGIN
    SELECT balance INTO v_balance FROM accounts WHERE name = 'Bob' FOR UPDATE;
    IF v_balance < 1000.00 THEN
        RAISE EXCEPTION 'Insufficient funds: Bob has %, needs 1000.00', v_balance;
    END IF;
    UPDATE accounts SET balance = balance - 1000.00 WHERE name = 'Bob';
    UPDATE accounts SET balance = balance + 1000.00 WHERE name = 'Wally';
END $$;
-- ERROR:  Insufficient funds: Bob has 400.00, needs 1000.00
ROLLBACK;
-- balances stay: Bob 400.00, Wally 1050.00 (nothing changed)
*/

-- Exercise 2: several savepoints
BEGIN;
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', '7Up', 2.00);
SAVEPOINT sp_inserted;
UPDATE products SET price = 2.20 WHERE product = '7Up';
SAVEPOINT sp_updated;
DELETE FROM products WHERE product = '7Up';
ROLLBACK TO sp_inserted;    -- undoes the DELETE and the UPDATE, the INSERT stays
COMMIT;

SELECT * FROM products ORDER BY id;
-- id | shop       | product | price
--  1 | Joe's Shop | Coke    |  2.50
--  2 | Joe's Shop | Pepsi   |  3.00
--  3 | Joe's Shop | 7Up     |  2.00
/*
Final state: 7Up exists with its ORIGINAL price 2.00. Rolling back to the first
savepoint cancelled everything after it (the update to 2.20 and the delete),
the second savepoint was also removed by that rollback. Only the INSERT was committed.
(If Tasks 4-6 were run before this, Coke/Pepsi are replaced by Fanta/Sprite,
 but 7Up is the same.)
*/

-- Exercise 3: two users withdraw from the same account at the same time
-- Alice has 1000.00. User 1 withdraws 300, user 2 withdraws 400. Correct result: 300.00
/*
Case 1: READ COMMITTED, the app reads the balance and writes the new value itself
 1. T1: BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
 2. T2: BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
 3. T1: SELECT balance FROM accounts WHERE name = 'Alice';     -> 1000.00
 4. T2: SELECT balance FROM accounts WHERE name = 'Alice';     -> 1000.00
 5. T1: UPDATE accounts SET balance = 700.00 WHERE name = 'Alice';   (1000 - 300)
 6. T1: COMMIT;
 7. T2: UPDATE accounts SET balance = 600.00 WHERE name = 'Alice';   (1000 - 400)
 8. T2: COMMIT;
    result: 600.00  <- WRONG, 700 was withdrawn but only 400 is missing (LOST UPDATE)

Case 2: READ COMMITTED, but UPDATE ... SET balance = balance - x
 1. T1: BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
 2. T2: BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
 3. T1: UPDATE accounts SET balance = balance - 300.00 WHERE name = 'Alice';
 4. T2: UPDATE accounts SET balance = balance - 400.00 WHERE name = 'Alice';
        -> T2 WAITS (row is locked by T1)
 5. T1: COMMIT;   -> T2 continues and uses the new value 700
 6. T2: COMMIT;
    result: 300.00  <- correct

Case 3: REPEATABLE READ
 1. T1: BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
 2. T2: BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
 3. T1: SELECT balance ...  -> 1000.00
 4. T2: SELECT balance ...  -> 1000.00
 5. T1: UPDATE accounts SET balance = balance - 300.00 WHERE name = 'Alice';
 6. T1: COMMIT;
 7. T2: UPDATE accounts SET balance = balance - 400.00 WHERE name = 'Alice';
        ERROR:  could not serialize access due to concurrent update
 8. T2: ROLLBACK;
    result: 700.00 - only T1 went through, T2 must retry (then it sees 700 and gets 300)

Case 4: SERIALIZABLE - same steps as case 3, same result:
        ERROR:  could not serialize access due to concurrent update
    result: 700.00, T2 must retry

Conclusion: READ COMMITTED is safe only if the change is done in one UPDATE
(balance = balance - x) or with SELECT ... FOR UPDATE. If the app reads and then
writes, READ COMMITTED loses updates. REPEATABLE READ and SERIALIZABLE never lose
the update: they cancel the second transaction and the app has to retry it.
*/

-- Exercise 4: Sells(shop, product, price) - Sally sees MAX < MIN
CREATE TABLE sells (
    shop    VARCHAR(50),
    product VARCHAR(50),
    price   DECIMAL(10, 2)
);
INSERT INTO sells VALUES
    ('Joe''s Bar', 'Bud', 2.50),
    ('Joe''s Bar', 'Miller', 3.00);

/*
Sally: (max) SELECT MAX(price) FROM sells WHERE shop = 'Joe''s Bar';
       (min) SELECT MIN(price) FROM sells WHERE shop = 'Joe''s Bar';
Joe:   (del) DELETE FROM sells WHERE shop = 'Joe''s Bar';
       (ins) INSERT INTO sells VALUES ('Joe''s Bar', 'Heineken', 3.50);

Problem - no transactions (every statement commits by itself), order (max)(del)(ins)(min):
 1. Sally: SELECT MAX(price) ...   -> 3.00   (Bud 2.50, Miller 3.00)
 2. Joe:   DELETE ...
 3. Joe:   INSERT Heineken 3.50
 4. Sally: SELECT MIN(price) ...   -> 3.50
    Sally got MAX = 3.00 and MIN = 3.50, so MAX < MIN, which is impossible for one moment.
    She mixed the old prices with the new ones.

Fix - Sally's two queries in one transaction, Joe's two statements in one transaction:
 1. Sally: BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
 2. Sally: SELECT MAX(price) ...   -> 3.00
 3. Joe:   BEGIN;
 4. Joe:   DELETE ...
 5. Joe:   INSERT Heineken 3.50
 6. Joe:   COMMIT;
 7. Sally: SELECT MIN(price) ...   -> 2.50   (still the old snapshot: max 3.00, min 2.50)
 8. Sally: COMMIT;
 9. Sally: MAX / MIN again         -> 3.50 / 3.50 (new data)
    Now Sally sees either all old prices or all new prices, never a mix.
    Joe's transaction also matters: with it, nobody can see the moment when his bar has
    no prices at all (between DELETE and INSERT).
*/


-- ==================== 5. SELF-ASSESSMENT QUESTIONS ====================
/*
1. ACID with examples (bank transfer 100 from Alice to Bob):
   Atomicity   - both UPDATEs happen or none, money is never lost halfway.
   Consistency - constraints still hold after it, e.g. CHECK (balance >= 0) can't be broken.
   Isolation   - another user checking balances during the transfer doesn't see the half-done state.
   Durability  - after COMMIT, the transfer stays even if the server crashes a second later.

2. COMMIT makes all changes of the transaction permanent and visible to others.
   ROLLBACK cancels all changes of the transaction, as if it never happened.

3. When only the last part of the work is wrong and the first part is correct - like
   Task 3, wrong receiver but the debit from Alice is fine. Also for long transactions
   with many steps, or to try an operation and go back if it fails, without losing the rest.

4. READ UNCOMMITTED - can see uncommitted data (dirty reads). In PostgreSQL works as READ COMMITTED.
   READ COMMITTED   - sees only committed data, but every statement sees the newest data,
                      so re-reading can give different values or rows. Default in PostgreSQL.
   REPEATABLE READ  - one snapshot for the whole transaction, rows read once don't change.
                      Standard allows phantoms, PostgreSQL prevents them too.
   SERIALIZABLE     - strongest, result is as if transactions ran one after another,
                      conflicts are cancelled with a serialization error (need retry).
   Higher level = more correctness, but more waiting/errors and less concurrency.

5. Reading data another transaction changed but hasn't committed. Allowed only by
   READ UNCOMMITTED (and in PostgreSQL not even there).

6. Reading the same row twice in one transaction and getting different values, because
   someone else changed and committed it in between. Example: I read Alice's balance =
   1000, another transaction withdraws 300 and commits, I read again and get 700.
   Possible in READ UNCOMMITTED and READ COMMITTED.

7. The same query returns new/missing rows the second time because another transaction
   inserted/deleted matching rows (Task 5 with Sprite). Prevented by SERIALIZABLE
   (standard); in PostgreSQL also by REPEATABLE READ.

8. With lots of users SERIALIZABLE causes many serialization errors and retries, and
   more overhead, so the throughput drops. READ COMMITTED never fails because of that,
   is fast and is enough for most simple operations (single UPDATEs like
   balance = balance - x are still safe).

9. Each transaction works with a consistent picture of the data and its changes are
   applied all together (atomic). Locks and isolation levels stop transactions from
   seeing each other's half-done work or overwriting each other (lost updates),
   so constraints and business rules stay true even with many users.

10. They are lost. On restart PostgreSQL uses the write-ahead log (WAL): committed
    transactions are restored, uncommitted ones are treated as rolled back.
*/


-- ==================== CONCLUSION ====================
/*
A transaction groups several statements into one unit: with COMMIT all of them are saved,
with ROLLBACK none of them, and SAVEPOINT lets me undo only part of the work. This keeps
data correct, like in the money transfer where both accounts must change together.
Isolation levels decide what a transaction sees from other transactions running at the
same time. READ COMMITTED sees new committed data on every query, REPEATABLE READ and
SERIALIZABLE keep one snapshot and cancel conflicting changes. In PostgreSQL dirty reads
never happen (READ UNCOMMITTED = READ COMMITTED) and REPEATABLE READ also stops phantoms.
The most important practical lesson for me is Exercise 3: reading a value and writing it
back in READ COMMITTED can silently lose an update, so I should use
balance = balance - x, SELECT ... FOR UPDATE, or a stronger isolation level with retries.
*/

SET search_path TO public;
