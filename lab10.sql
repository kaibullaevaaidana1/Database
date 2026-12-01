-- ============================================================================
-- LABORATORY WORK №10: SQL Transactions and Isolation Levels
    --Kaibulla Aidana
-- ============================================================================

-- ============================================================================
-- 3.1 SETUP: Create Test Database
-- ============================================================================

DROP TABLE IF EXISTS sells;
DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS products;

CREATE TABLE accounts (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    balance DECIMAL(10, 2) DEFAULT 0.00
);

CREATE TABLE products (
    id SERIAL PRIMARY KEY,
    shop VARCHAR(100) NOT NULL,
    product VARCHAR(100) NOT NULL,
    price DECIMAL(10, 2) NOT NULL
);

INSERT INTO accounts (name, balance) VALUES
    ('Alice', 1000.00),
    ('Bob', 500.00),
    ('Wally', 750.00);

INSERT INTO products (shop, product, price) VALUES
    ('Joe''s Shop', 'Coke', 2.50),
    ('Joe''s Shop', 'Pepsi', 3.00);


-- ============================================================================
-- 3.2 TASK 1: Basic Transaction with COMMIT
-- ============================================================================

BEGIN;

UPDATE accounts
SET balance = balance - 100.00
WHERE name = 'Alice';

UPDATE accounts
SET balance = balance + 100.00
WHERE name = 'Bob';

COMMIT;

SELECT * FROM accounts ORDER BY id;

/*
ANSWERS TO TASK 1 QUESTIONS:
a) Balances after the transaction:
   - Alice: 900.00
   - Bob: 600.00
   - Wally: 750.00 (unchanged)

b) Why is it important to group these two UPDATE statements in a single transaction?
   - To ensure atomicity and consistency: either both the debit and credit
     succeed together, or neither takes effect, preserving the total money
     in the database.

c) What would happen if the system crashed between the two UPDATE statements
   without a transaction?
   - Alice's balance would already be reduced by 100.00 (auto-committed), while
     Bob's balance would not be increased. 100.00 would be lost, leaving the
     database in an inconsistent state.
*/


-- ============================================================================
-- 3.3 TASK 2: Using ROLLBACK
-- ============================================================================

BEGIN;

UPDATE accounts
SET balance = balance - 500.00
WHERE name = 'Alice';

-- Uncommitted balance inside transaction (400.00)
SELECT * FROM accounts WHERE name = 'Alice';

ROLLBACK;

-- Restored balance after ROLLBACK (900.00)
SELECT * FROM accounts WHERE name = 'Alice';

/*
ANSWERS TO TASK 2 QUESTIONS:
a) Alice's balance after the UPDATE but before ROLLBACK: 400.00.
b) Alice's balance after ROLLBACK: 900.00.
c) Situations to use ROLLBACK in a real application:
   - Insufficient funds, invalid input/business rule failure, constraint
     violations, or a failed step in a multi-statement workflow.
*/


-- ============================================================================
-- 3.4 TASK 3: Working with SAVEPOINTS
-- ============================================================================

BEGIN;

UPDATE accounts
SET balance = balance - 100.00
WHERE name = 'Alice';

SAVEPOINT my_savepoint;

UPDATE accounts
SET balance = balance + 100.00
WHERE name = 'Bob';

ROLLBACK TO my_savepoint;

UPDATE accounts
SET balance = balance + 100.00
WHERE name = 'Wally';

COMMIT;

SELECT * FROM accounts ORDER BY id;

/*
ANSWERS TO TASK 3 QUESTIONS:
a) Balances after COMMIT:
   - Alice: 800.00
   - Bob: 600.00
   - Wally: 850.00

b) Was Bob's account ever credited? Why or why not in the final state?
   - Temporarily inside the transaction before ROLLBACK TO my_savepoint, yes;
     in the final state, no (Bob is 600.00) because ROLLBACK TO my_savepoint
     undid that update before COMMIT, and other sessions never saw the
     uncommitted change.

c) Advantage of using SAVEPOINT over starting a new transaction:
   - Lets you roll back only a mistaken/failed sub-step while keeping earlier
     valid steps and locks, without discarding everything or restarting.
*/


-- ============================================================================
-- 3.5 TASK 4: Isolation Level Demonstration (Use 2 Console Tabs in DataGrip)
-- ============================================================================

-- --- Scenario A: READ COMMITTED ---
-- [Console 1]
BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT * FROM products WHERE shop = 'Joe''s Shop'; -- Coke (2.50), Pepsi (3.00)

-- [Console 2]
BEGIN;
DELETE FROM products WHERE shop = 'Joe''s Shop';
INSERT INTO products (shop, product, price)
VALUES ('Joe''s Shop', 'Fanta', 3.50);
COMMIT;

-- [Console 1 - after Console 2 commits]
SELECT * FROM products WHERE shop = 'Joe''s Shop'; -- Only Fanta (3.50)
COMMIT;


-- --- Scenario B: SERIALIZABLE ---
-- [Console 1]
BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SELECT * FROM products WHERE shop = 'Joe''s Shop'; -- Snapshot at start of transaction

-- [Console 2]
BEGIN;
DELETE FROM products WHERE shop = 'Joe''s Shop';
INSERT INTO products (shop, product, price)
VALUES ('Joe''s Shop', 'Fanta', 3.50);
COMMIT;

-- [Console 1 - after Console 2 commits]
SELECT * FROM products WHERE shop = 'Joe''s Shop'; -- Still sees original snapshot
COMMIT;

/*
ANSWERS TO TASK 4 QUESTIONS:
a) In Scenario A (READ COMMITTED):
   - Before Console 2 commits: Console 1 sees Coke (2.50) and Pepsi (3.00).
   - After Console 2 commits: Console 1 sees only Fanta (3.50).

b) In Scenario B (SERIALIZABLE):
   - Console 1 sees the same snapshot from before Console 2's changes on both
     reads (and if Console 1 attempts a conflicting write afterward, PostgreSQL
     raises serialization error 40001).

c) Difference between READ COMMITTED and SERIALIZABLE:
   - READ COMMITTED takes a snapshot per statement and immediately sees newly
     committed changes from other sessions (allowing non-repeatable reads and
     phantoms).
   - SERIALIZABLE guarantees serializable execution across the transaction,
     preventing stale/mixed views and serialization anomalies.
*/


-- ============================================================================
-- 3.6 TASK 5: Phantom Read Demonstration (Use 2 Console Tabs in DataGrip)
-- ============================================================================

-- [Console 1]
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT MAX(price), MIN(price)
FROM products
WHERE shop = 'Joe''s Shop';

-- [Console 2]
BEGIN;
INSERT INTO products (shop, product, price)
VALUES ('Joe''s Shop', 'Sprite', 4.00);
COMMIT;

-- [Console 1 - after Console 2 commits]
SELECT MAX(price), MIN(price)
FROM products
WHERE shop = 'Joe''s Shop';
COMMIT;

/*
ANSWERS TO TASK 5 QUESTIONS:
a) Does Terminal/Console 1 see the new product inserted by Terminal/Console 2?
   - In PostgreSQL: No, because PostgreSQL's REPEATABLE READ uses a
     transaction-level snapshot, keeping MAX(price) and MIN(price) unchanged.
     (By theoretical SQL standard rules, REPEATABLE READ allows phantoms.)

b) What is a phantom read?
   - Re-running a search/range query in the same transaction and seeing new rows
     ("phantoms") inserted and committed by another transaction.

c) Which isolation level prevents phantom reads?
   - SERIALIZABLE across all SQL engines (and REPEATABLE READ in PostgreSQL).
*/


-- ============================================================================
-- 3.7 TASK 6: Dirty Read Demonstration (Use 2 Console Tabs in DataGrip)
-- ============================================================================

-- [Console 1]
BEGIN TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
SELECT * FROM products WHERE shop = 'Joe''s Shop';

-- [Console 2 - UPDATE without committing]
BEGIN;
UPDATE products
SET price = 99.99
WHERE product = 'Fanta';
-- Wait before rolling back

-- [Console 1 - read while Console 2 is uncommitted]
SELECT * FROM products WHERE shop = 'Joe''s Shop';

-- [Console 2 - ROLLBACK]
ROLLBACK;

-- [Console 1 - read after ROLLBACK, then COMMIT]
SELECT * FROM products WHERE shop = 'Joe''s Shop';
COMMIT;

/*
ANSWERS TO TASK 6 QUESTIONS:
a) Did Terminal/Console 1 see the price of 99.99? Why is this problematic?
   - In databases that truly allow dirty reads, yes—which is problematic because
     99.99 was rolled back and never committed, so reading it relies on invalid
     data. (PostgreSQL upgrades READ UNCOMMITTED to READ COMMITTED, so it
     does not show 99.99.)

b) What is a dirty read?
   - Reading uncommitted changes made by another concurrent transaction that may
     later be rolled back.

c) Why should READ UNCOMMITTED be avoided in most applications?
   - Acting on uncommitted data that might roll back leads to incorrect
     calculations, false reports, and inconsistent business state.
*/


-- ============================================================================
-- 4. INDEPENDENT EXERCISES
-- ============================================================================

-- --- Exercise 1: Transfer $200 from Bob to Wally if Bob has sufficient funds ---
DO $$
DECLARE
    v_bob_balance DECIMAL(10, 2);
BEGIN
    SELECT balance
    INTO v_bob_balance
    FROM accounts
    WHERE name = 'Bob'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Account Bob not found';
    ELSIF v_bob_balance < 200.00 THEN
        RAISE EXCEPTION 'Insufficient funds for Bob: balance is %, required 200.00', v_bob_balance;
    END IF;

    UPDATE accounts
    SET balance = balance - 200.00
    WHERE name = 'Bob';

    UPDATE accounts
    SET balance = balance + 200.00
    WHERE name = 'Wally';

    RAISE NOTICE 'Transferred $200.00 from Bob to Wally successfully.';
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'Transfer aborted: %', SQLERRM;
        RAISE;
END $$;

SELECT * FROM accounts ORDER BY id;


-- --- Exercise 2: Multiple Savepoints on products ---
BEGIN;

INSERT INTO products (shop, product, price)
VALUES ('Joe''s Shop', 'Mountain Dew', 2.75);

SAVEPOINT sp_1;

UPDATE products
SET price = 3.25
WHERE shop = 'Joe''s Shop' AND product = 'Mountain Dew';

SAVEPOINT sp_2;

DELETE FROM products
WHERE shop = 'Joe''s Shop' AND product = 'Mountain Dew';

ROLLBACK TO sp_1;

COMMIT;

SELECT * FROM products ORDER BY id;
/*
EXERCISE 2 FINAL STATE:
- Rolling back to sp_1 undoes both the DELETE and the price UPDATE (3.25).
- The inserted product ('Joe''s Shop', 'Mountain Dew', 2.75) remains in
  products along with the existing rows.
*/


-- --- Exercise 3: Concurrent Withdrawals from the Same Account ---
-- Unsafe example (READ COMMITTED without locking: two sessions both see 800.00
-- and withdraw 600.00 -> final balance -400.00):
-- [Console 1] BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED; SELECT balance FROM accounts WHERE name = 'Alice';
-- [Console 2] BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED; SELECT balance FROM accounts WHERE name = 'Alice';
-- [Console 1] UPDATE accounts SET balance = balance - 600.00 WHERE name = 'Alice'; COMMIT;
-- [Console 2] UPDATE accounts SET balance = balance - 600.00 WHERE name = 'Alice'; COMMIT;

-- Safe Method 1: Pessimistic row lock with FOR UPDATE
BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT balance
FROM accounts
WHERE name = 'Alice'
FOR UPDATE;

UPDATE accounts
SET balance = balance - 600.00
WHERE name = 'Alice' AND balance >= 600.00;
COMMIT;

-- Safe Method 2: SERIALIZABLE isolation (conflicting concurrent writer gets 40001 and retries)
BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;
UPDATE accounts
SET balance = balance - 600.00
WHERE name = 'Alice' AND balance >= 600.00;
COMMIT;


-- --- Exercise 4: Sells(shop, product, price) — MAX < MIN Anomaly and Fix ---
CREATE TABLE IF NOT EXISTS sells (
    shop VARCHAR(100) NOT NULL,
    product VARCHAR(100) NOT NULL,
    price DECIMAL(10, 2) NOT NULL
);

DELETE FROM sells;
INSERT INTO sells (shop, product, price) VALUES
    ('Joe''s Shop', 'Cola', 2.00),
    ('Joe''s Shop', 'Water', 5.00);

-- Problem (no transactions / separate statements):
-- Joe raises Cola from 2.00 to 6.00:
UPDATE sells SET price = 6.00 WHERE shop = 'Joe''s Shop' AND product = 'Cola';
-- Sally checks MAX(price) (sees 6.00), or if Joe updates prices in two separate
-- steps while Sally reads between them, Sally sees inconsistent/split bounds:
SELECT MAX(price) FROM sells WHERE shop = 'Joe''s Shop';
UPDATE sells SET price = 8.00 WHERE shop = 'Joe''s Shop' AND product = 'Cola';
UPDATE sells SET price = 7.00 WHERE shop = 'Joe''s Shop' AND product = 'Water';
SELECT MIN(price) FROM sells WHERE shop = 'Joe''s Shop';

-- Fix (atomic transaction for Joe + REPEATABLE READ / SERIALIZABLE snapshot for Sally):
BEGIN;
UPDATE sells SET price = 8.00 WHERE shop = 'Joe''s Shop' AND product = 'Cola';
UPDATE sells SET price = 7.00 WHERE shop = 'Joe''s Shop' AND product = 'Water';
COMMIT;

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT MAX(price), MIN(price)
FROM sells
WHERE shop = 'Joe''s Shop';
COMMIT;


-- ============================================================================
-- 5. QUESTIONS FOR SELF-ASSESSMENT (Answers in Comments)
-- ============================================================================
/*
1. ACID properties with practical examples:
   - Atomicity: Transferring $100 between accounts — either both debit and
     credit succeed or neither applies.
   - Consistency: A CHECK (balance >= 0) constraint prevents an account balance
     from dropping below zero.
   - Isolation: Two buyers checking out the last item at once do not both claim
     the same single unit.
   - Durability: After COMMIT, a completed payment stays saved even if the
     server loses power.

2. Difference between COMMIT and ROLLBACK:
   - COMMIT permanently saves all changes made in the current transaction.
   - ROLLBACK discards all uncommitted changes since BEGIN (or since a SAVEPOINT).

3. When to use SAVEPOINT instead of a full ROLLBACK:
   - When only a specific step inside a transaction needs to be undone while
     preserving earlier valid steps and transaction state.

4. Compare and contrast the four SQL isolation levels:
   - READ UNCOMMITTED: Lowest isolation; allows dirty, non-repeatable, and
     phantom reads.
   - READ COMMITTED: Reads only committed data per statement; prevents dirty
     reads, allows non-repeatable and phantom reads.
   - REPEATABLE READ: Keeps repeated reads consistent; prevents dirty and
     non-repeatable reads (and phantoms in PostgreSQL).
   - SERIALIZABLE: Highest isolation; enforces serializable execution,
     preventing dirty, non-repeatable, phantom reads, and write anomalies,
     with higher contention/retry overhead.

5. Dirty read & allowing isolation level:
   - Reading uncommitted changes from another transaction that may roll back;
     allowed by READ UNCOMMITTED (though PostgreSQL maps it to READ COMMITTED).

6. Non-repeatable read & example:
   - Reading the same row twice in one transaction and seeing different values
     due to another committed transaction updating/deleting it. Example:
     reading Pepsi at 3.00, another transaction updates Pepsi to 3.50 and
     commits, and re-reading gives 3.50.

7. Phantom read & preventing isolation levels:
   - Re-running a filter/range query in a transaction and seeing newly
     inserted/committed rows. Prevented by SERIALIZABLE (and REPEATABLE READ
     in PostgreSQL).

8. Why choose READ COMMITTED over SERIALIZABLE in high-traffic apps:
   - Less lock/snapshot overhead, higher concurrency, and fewer serialization
     aborts (SQLSTATE 40001) requiring application retries.

9. How transactions maintain consistency under concurrent access:
   - By making multi-step changes atomic, isolating uncommitted writes, enforcing
     constraints, and coordinating conflicting writes with locks/snapshots.

10. Uncommitted changes after a database crash:
    - They are rolled back/discarded on recovery; only committed changes in the
      write-ahead log (WAL) survive.
*/


-- ============================================================================
-- 6. CONCLUSION
-- ============================================================================
/*
This labwork covered how SQL transactions and isolation levels maintain data
integrity under concurrency using BEGIN, COMMIT, ROLLBACK, SAVEPOINT, and
isolation modes (READ UNCOMMITTED, READ COMMITTED, REPEATABLE READ, and
SERIALIZABLE), illustrating how consistency guarantees balance against
concurrency anomalies and performance trade-offs.
*/