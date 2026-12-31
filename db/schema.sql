--
-- PostgreSQL database dump
--

\restrict 1ptuPUemHiRaddJHBvco6OUIQrWpZRwJq36Y9bXIzJk3P5cdVt8irs6Uh2d0dY1

-- Dumped from database version 17.12 (Debian 17.12-0+deb13u1)
-- Dumped by pg_dump version 17.12 (Debian 17.12-0+deb13u1)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: refresh_member_count(); Type: FUNCTION; Schema: public; Owner: almottaqed
--

CREATE FUNCTION public.refresh_member_count() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE households SET member_count = member_count + 1
        WHERE id = NEW.household_id;

    ELSIF TG_OP = 'DELETE' THEN
        UPDATE households SET member_count = member_count - 1
        WHERE id = OLD.household_id;

    ELSIF TG_OP = 'UPDATE' THEN
        IF NEW.household_id <> OLD.household_id THEN
            UPDATE households SET member_count = member_count - 1
            WHERE id = OLD.household_id;
            UPDATE households SET member_count = member_count + 1
            WHERE id = NEW.household_id;
        END IF;
    END IF;
    RETURN NULL;
END;
$$;


ALTER FUNCTION public.refresh_member_count() OWNER TO almottaqed;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: aid_logs; Type: TABLE; Schema: public; Owner: almottaqed
--

CREATE TABLE public.aid_logs (
    id integer NOT NULL,
    household_id integer NOT NULL,
    aid_type_id integer NOT NULL,
    distribution_date date DEFAULT now() NOT NULL,
    quantity integer NOT NULL,
    given_by integer NOT NULL,
    objected_by_household boolean DEFAULT false NOT NULL,
    household_objection_reason text,
    override_reason text,
    CONSTRAINT aid_logs_quantity_check CHECK ((quantity > 0))
);


ALTER TABLE public.aid_logs OWNER TO almottaqed;

--
-- Name: aid_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: almottaqed
--

CREATE SEQUENCE public.aid_logs_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.aid_logs_id_seq OWNER TO almottaqed;

--
-- Name: aid_logs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: almottaqed
--

ALTER SEQUENCE public.aid_logs_id_seq OWNED BY public.aid_logs.id;


--
-- Name: aid_types; Type: TABLE; Schema: public; Owner: almottaqed
--

CREATE TABLE public.aid_types (
    id integer NOT NULL,
    name character varying(100) NOT NULL,
    description text,
    min_days_between integer NOT NULL,
    CONSTRAINT aid_types_min_days_between_check CHECK ((min_days_between >= 0))
);


ALTER TABLE public.aid_types OWNER TO almottaqed;

--
-- Name: aid_types_id_seq; Type: SEQUENCE; Schema: public; Owner: almottaqed
--

CREATE SEQUENCE public.aid_types_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.aid_types_id_seq OWNER TO almottaqed;

--
-- Name: aid_types_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: almottaqed
--

ALTER SEQUENCE public.aid_types_id_seq OWNED BY public.aid_types.id;


--
-- Name: areas; Type: TABLE; Schema: public; Owner: almottaqed
--

CREATE TABLE public.areas (
    id integer NOT NULL,
    name character varying(50) NOT NULL
);


ALTER TABLE public.areas OWNER TO almottaqed;

--
-- Name: areas_id_seq; Type: SEQUENCE; Schema: public; Owner: almottaqed
--

CREATE SEQUENCE public.areas_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.areas_id_seq OWNER TO almottaqed;

--
-- Name: areas_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: almottaqed
--

ALTER SEQUENCE public.areas_id_seq OWNED BY public.areas.id;


--
-- Name: givers; Type: TABLE; Schema: public; Owner: almottaqed
--

CREATE TABLE public.givers (
    id integer NOT NULL,
    name character varying(100) NOT NULL,
    username character varying(50) NOT NULL,
    password_hash character varying(255) NOT NULL,
    role character varying(20) NOT NULL,
    description text,
    can_manage_households boolean DEFAULT false NOT NULL,
    can_manage_aid_types boolean DEFAULT false NOT NULL,
    CONSTRAINT givers_role_check CHECK (((role)::text = ANY ((ARRAY['org'::character varying, 'volunteer'::character varying])::text[])))
);


ALTER TABLE public.givers OWNER TO almottaqed;

--
-- Name: givers_id_seq; Type: SEQUENCE; Schema: public; Owner: almottaqed
--

CREATE SEQUENCE public.givers_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.givers_id_seq OWNER TO almottaqed;

--
-- Name: givers_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: almottaqed
--

ALTER SEQUENCE public.givers_id_seq OWNED BY public.givers.id;


--
-- Name: households; Type: TABLE; Schema: public; Owner: almottaqed
--

CREATE TABLE public.households (
    id integer NOT NULL,
    id_number character varying(20) NOT NULL,
    name character varying(100) NOT NULL,
    area_id integer NOT NULL,
    password_hash character varying(255) NOT NULL,
    member_count integer DEFAULT 1 NOT NULL,
    status character varying(12) DEFAULT 'pending'::character varying NOT NULL,
    CONSTRAINT households_member_count_check CHECK ((member_count > 0)),
    CONSTRAINT households_status_check CHECK (((status)::text = ANY ((ARRAY['pending'::character varying, 'verified'::character varying, 'unverified'::character varying])::text[])))
);


ALTER TABLE public.households OWNER TO almottaqed;

--
-- Name: households_id_seq; Type: SEQUENCE; Schema: public; Owner: almottaqed
--

CREATE SEQUENCE public.households_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.households_id_seq OWNER TO almottaqed;

--
-- Name: households_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: almottaqed
--

ALTER SEQUENCE public.households_id_seq OWNED BY public.households.id;


--
-- Name: members; Type: TABLE; Schema: public; Owner: almottaqed
--

CREATE TABLE public.members (
    id integer NOT NULL,
    household_id integer NOT NULL,
    name character varying(100) NOT NULL,
    birth_date date NOT NULL,
    gender character varying(10) NOT NULL,
    relationship character varying(50) NOT NULL,
    id_number character varying(20) NOT NULL,
    CONSTRAINT members_gender_check CHECK (((gender)::text = ANY ((ARRAY['male'::character varying, 'female'::character varying])::text[]))),
    CONSTRAINT members_relationship_check CHECK (((relationship)::text = ANY ((ARRAY['head'::character varying, 'spouse'::character varying, 'child'::character varying, 'parent'::character varying, 'sibling'::character varying, 'other'::character varying])::text[])))
);


ALTER TABLE public.members OWNER TO almottaqed;

--
-- Name: members_id_seq; Type: SEQUENCE; Schema: public; Owner: almottaqed
--

CREATE SEQUENCE public.members_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.members_id_seq OWNER TO almottaqed;

--
-- Name: members_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: almottaqed
--

ALTER SEQUENCE public.members_id_seq OWNED BY public.members.id;


--
-- Name: aid_logs id; Type: DEFAULT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.aid_logs ALTER COLUMN id SET DEFAULT nextval('public.aid_logs_id_seq'::regclass);


--
-- Name: aid_types id; Type: DEFAULT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.aid_types ALTER COLUMN id SET DEFAULT nextval('public.aid_types_id_seq'::regclass);


--
-- Name: areas id; Type: DEFAULT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.areas ALTER COLUMN id SET DEFAULT nextval('public.areas_id_seq'::regclass);


--
-- Name: givers id; Type: DEFAULT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.givers ALTER COLUMN id SET DEFAULT nextval('public.givers_id_seq'::regclass);


--
-- Name: households id; Type: DEFAULT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.households ALTER COLUMN id SET DEFAULT nextval('public.households_id_seq'::regclass);


--
-- Name: members id; Type: DEFAULT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.members ALTER COLUMN id SET DEFAULT nextval('public.members_id_seq'::regclass);


--
-- Name: aid_logs_id_seq; Type: SEQUENCE SET; Schema: public; Owner: almottaqed
--

SELECT pg_catalog.setval('public.aid_logs_id_seq', 8, true);


--
-- Name: aid_types_id_seq; Type: SEQUENCE SET; Schema: public; Owner: almottaqed
--

SELECT pg_catalog.setval('public.aid_types_id_seq', 3, true);


--
-- Name: areas_id_seq; Type: SEQUENCE SET; Schema: public; Owner: almottaqed
--

SELECT pg_catalog.setval('public.areas_id_seq', 1, true);


--
-- Name: givers_id_seq; Type: SEQUENCE SET; Schema: public; Owner: almottaqed
--

SELECT pg_catalog.setval('public.givers_id_seq', 4, true);


--
-- Name: households_id_seq; Type: SEQUENCE SET; Schema: public; Owner: almottaqed
--

SELECT pg_catalog.setval('public.households_id_seq', 8, true);


--
-- Name: members_id_seq; Type: SEQUENCE SET; Schema: public; Owner: almottaqed
--

SELECT pg_catalog.setval('public.members_id_seq', 9, true);


--
-- Name: aid_logs aid_logs_household_id_aid_type_id_distribution_date_key; Type: CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.aid_logs
    ADD CONSTRAINT aid_logs_household_id_aid_type_id_distribution_date_key UNIQUE (household_id, aid_type_id, distribution_date);


--
-- Name: aid_logs aid_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.aid_logs
    ADD CONSTRAINT aid_logs_pkey PRIMARY KEY (id);


--
-- Name: aid_types aid_types_name_key; Type: CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.aid_types
    ADD CONSTRAINT aid_types_name_key UNIQUE (name);


--
-- Name: aid_types aid_types_pkey; Type: CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.aid_types
    ADD CONSTRAINT aid_types_pkey PRIMARY KEY (id);


--
-- Name: areas areas_name_key; Type: CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.areas
    ADD CONSTRAINT areas_name_key UNIQUE (name);


--
-- Name: areas areas_pkey; Type: CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.areas
    ADD CONSTRAINT areas_pkey PRIMARY KEY (id);


--
-- Name: givers givers_pkey; Type: CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.givers
    ADD CONSTRAINT givers_pkey PRIMARY KEY (id);


--
-- Name: givers givers_username_key; Type: CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.givers
    ADD CONSTRAINT givers_username_key UNIQUE (username);


--
-- Name: households households_id_number_key; Type: CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.households
    ADD CONSTRAINT households_id_number_key UNIQUE (id_number);


--
-- Name: households households_pkey; Type: CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.households
    ADD CONSTRAINT households_pkey PRIMARY KEY (id);


--
-- Name: members members_id_number_key; Type: CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT members_id_number_key UNIQUE (id_number);


--
-- Name: members members_pkey; Type: CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT members_pkey PRIMARY KEY (id);


--
-- Name: aid_logs aid_logs_aid_type_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.aid_logs
    ADD CONSTRAINT aid_logs_aid_type_id_fkey FOREIGN KEY (aid_type_id) REFERENCES public.aid_types(id) ON DELETE CASCADE;


--
-- Name: aid_logs aid_logs_given_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.aid_logs
    ADD CONSTRAINT aid_logs_given_by_fkey FOREIGN KEY (given_by) REFERENCES public.givers(id);


--
-- Name: aid_logs aid_logs_household_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.aid_logs
    ADD CONSTRAINT aid_logs_household_id_fkey FOREIGN KEY (household_id) REFERENCES public.households(id) ON DELETE CASCADE;


--
-- Name: households households_area_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.households
    ADD CONSTRAINT households_area_id_fkey FOREIGN KEY (area_id) REFERENCES public.areas(id) ON DELETE RESTRICT;


--
-- Name: members members_household_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: almottaqed
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT members_household_id_fkey FOREIGN KEY (household_id) REFERENCES public.households(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

\unrestrict 1ptuPUemHiRaddJHBvco6OUIQrWpZRwJq36Y9bXIzJk3P5cdVt8irs6Uh2d0dY1

